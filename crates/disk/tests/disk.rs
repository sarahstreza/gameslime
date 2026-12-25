//! What a disk holds after files come and go. The numbers in the first test are from
//! `docs/station/DISK.md`, by hand.

use slime_disk::{Disk, Kind};

const MB: usize = 1 << 20;

fn long(disk: &Disk, at: usize) -> u32 {
    u32::from_le_bytes(disk.data()[at..at + 4].try_into().unwrap())
}

/// Every file as `path: size`, from every folder.
fn tree(disk: &Disk, folder: &str) -> Vec<String> {
    let mut all = Vec::new();
    for entry in disk.list(folder).unwrap() {
        let path = if folder.is_empty() { entry.name } else { format!("{folder}/{}", entry.name) };
        match entry.kind {
            Kind::File => all.push(format!("{path}: {}", entry.size)),
            Kind::Folder => all.extend(std::iter::once(format!("{path}/")).chain(tree(disk, &path))),
        }
    }
    all
}

#[test]
fn a_disk_is_laid_out_as_its_page_says() {
    let mut disk = Disk::new(40 * MB, "Test").unwrap();
    let text = [b'x'; 5000];
    disk.write("system/start", &text, true, 77).unwrap();
    let data = disk.data();
    assert_eq!(&data[..8], b"SLIMDISK");
    // 10,240 clusters need 40,960 bytes of table. With the header's 512 that lies in 11 clusters.
    assert_eq!([long(&disk, 8), long(&disk, 12), long(&disk, 16)], [1, 10_240, 11]);
    assert_eq!(&data[20..25], b"Test\0");
    let next = |cluster: usize| long(&disk, 512 + cluster * 4);
    assert_eq!([next(0), next(10), next(11)], [u32::MAX; 3]);
    // The folder is cluster 12. The file has 13 and 14.
    assert_eq!([next(12), next(13), next(14), next(15)], [u32::MAX, 14, u32::MAX, 0]);
    let root = 11 * 4096;
    assert_eq!(data[root..root + 4], [2, 0, 0, 0]);
    assert_eq!([long(&disk, root + 4), long(&disk, root + 8), long(&disk, root + 12)], [12, 0, 77]);
    assert_eq!(&data[root + 16..root + 23], b"system\0");
    let start = 12 * 4096;
    assert_eq!(data[start..start + 4], [1, 0, 1, 0]);
    assert_eq!([long(&disk, start + 4), long(&disk, start + 8), long(&disk, start + 12)], [13, 5000, 77]);
    assert_eq!(&data[start + 16..start + 22], b"start\0");
    assert_eq!(data[13 * 4096..13 * 4096 + 5000], text);
    assert!(data[13 * 4096 + 5000..].iter().all(|&byte| byte == 0));
}

#[test]
fn files_come_and_go() {
    let mut disk = Disk::new(MB, "").unwrap();
    let empty = disk.free();
    disk.write("a", b"first", false, 1).unwrap();
    disk.write("a", &[7; 9000], false, 2).unwrap();
    disk.write("empty", b"", false, 2).unwrap();
    // More than the 32 entries of one cluster.
    for number in 0..40 {
        disk.write(&format!("many/deep/{number:02}"), &[number; 10], false, 3).unwrap();
    }
    assert_eq!(disk.read("a").unwrap(), [7; 9000]);
    assert_eq!(disk.read("empty").unwrap(), []);
    assert_eq!(disk.read("many/deep/39").unwrap(), [39; 10]);
    let all = tree(&disk, "");
    assert_eq!((all.len(), &all[0], &all[4]), (44, &"a: 9000".into(), &"many/deep/00: 10".into()));
    // The zeros that an image leaves out come back.
    assert!(disk.image().len() < MB);
    let again = Disk::open(disk.image().to_vec()).unwrap();
    assert_eq!(again.data(), disk.data());
    for path in ["a", "empty", "many"] {
        disk.remove(path).unwrap();
    }
    assert_eq!((tree(&disk, "").len(), disk.free()), (0, empty));
}

#[test]
fn what_cannot_be_done_changes_nothing() {
    let mut disk = Disk::new(64 << 10, "").unwrap();
    disk.write("a", b"1", false, 0).unwrap();
    disk.make_folder("b", 0).unwrap();
    let before = disk.data().to_vec();
    for (path, size, expected) in [
        ("", 1, "\"\" is not a name"),
        ("..", 1, "\"..\" is not a name"),
        ("c\n", 1, "is not a name"),
        ("b", 1, "`b` is a folder"),
        ("a/c", 1, "is a file, not a folder"),
        ("big", 1 << 20, "the disk is full: 49152 bytes are free, and this needs 1048576"),
    ] {
        let error = disk.write(path, &vec![1; size], false, 0).unwrap_err();
        assert!(error.contains(expected), "{path}: {error}");
        assert!(disk.data() == before, "{path}");
    }
    assert!(disk.write(&"x".repeat(112), b"", false, 0).is_err());
    assert!(disk.read("c").unwrap_err().contains("there is no `c`"));
    assert!(disk.read("b").unwrap_err().contains("is a folder"));
    assert!(disk.remove("c/d").unwrap_err().contains("there is no folder `c`"));
}

#[test]
fn damage_is_found_when_a_disk_is_opened() {
    let mut disk = Disk::new(MB, "").unwrap();
    disk.write("a", &[1; 5000], false, 0).unwrap();
    disk.write("b/c", &[1; 5000], false, 0).unwrap();
    let good = disk.data().to_vec();
    Disk::open(good.clone()).unwrap();
    assert!(Disk::open(b"hello".to_vec()).unwrap_err().contains("not a disk"));
    let root = long(&disk, 16) as usize * 4096;
    let file = long(&disk, root + 4);
    for (at, value, expected) in [
        (8, 2, "format 2"),
        (12, 1, "too few clusters"),
        (12, u32::MAX, "takes up to"),
        (512 + file as usize * 4, file, "is not its own"),
        (512 + file as usize * 4, 1_000_000, "is not its own"),
        (root + 128 + 4, file, "is not its own"),
        (root + 4, 0, "has 5000 bytes in 0"),
        (root + 8, 20_000, "has 20000 bytes in 8192"),
        (root, 3, "neither a file nor a folder"),
        (root + 16, 0, "is not a name"),
        (52, 4, "has 4 changes to make"),
    ] {
        let mut data = good.clone();
        data[at..at + 4].copy_from_slice(&u32::to_le_bytes(value));
        let error = Disk::open(data).unwrap_err();
        assert!(error.contains(expected), "{expected}: {error}");
    }
}

#[test]
fn what_a_power_cut_can_leave_is_no_damage() {
    let mut disk = Disk::new(MB, "").unwrap();
    disk.write("a", &[1; 5000], false, 0).unwrap();
    let mut data = disk.data().to_vec();
    let root = long(&disk, 16) as usize * 4096;
    // More clusters than its bytes need.
    data[root + 8..][..4].copy_from_slice(&100u32.to_le_bytes());
    assert_eq!(Disk::open(data).unwrap().read("a").unwrap(), [1; 100]);
    // Changes in the header: the entry goes to another place, under another name.
    let mut data = disk.data().to_vec();
    let mut entry = data[root..root + 128].to_vec();
    entry[16] = b'b';
    let mut changes = 2u32.to_le_bytes().to_vec();
    for (at, entry) in [(128, entry), (0, vec![0; 128])] {
        changes.extend(long(&disk, 16).to_le_bytes());
        changes.extend(u32::to_le_bytes(at));
        changes.extend(entry);
    }
    data[52..][..changes.len()].copy_from_slice(&changes);
    let disk = Disk::open(data).unwrap();
    assert_eq!(tree(&disk, ""), ["b: 5000"]);
    assert_eq!(disk.read("b").unwrap(), [1; 5000]);
    assert_eq!(long(&disk, 52), 0);
}

#[test]
fn a_cartridge_has_a_disk_that_ends_with_its_files() {
    let mut disk = Disk::new(1 << 20, "Cart").unwrap();
    disk.write("gone", &[1; 9000], false, 0).unwrap();
    disk.write("a/b", &[2; 5000], true, 7).unwrap();
    let cartridge = disk.onto_cartridge(&[9; 700]);
    assert_eq!(cartridge[..700], [9; 700]);
    assert_eq!(cartridge[700..1024], [0; 324]);
    // The header, the outermost folder, 3 clusters of `gone`, a folder and 2 clusters of `b`.
    assert_eq!(cartridge.len(), 1024 + 8 * 4096);
    let small = Disk::open(cartridge[1024..].to_vec()).unwrap();
    assert_eq!(tree(&small, ""), tree(&disk, ""));
    assert_eq!(small.read("a/b").unwrap(), [2; 5000]);
    assert_eq!(small.free(), 0);
}
