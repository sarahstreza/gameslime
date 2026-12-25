//! The files on a disk of Slime Station 1, as `docs/station/DISK.md` defines them. `slime disk` uses
//! this, and so do tests of what the computer itself reads and writes.

pub mod date;

const BLOCK: usize = 512;
const CLUSTER: usize = 8 * BLOCK;
const ENTRY: usize = 128;
const MAGIC: &[u8] = b"SLIMDISK";
const VERSION: u32 = 1;
/// Bytes of the largest disk that this takes, so that a damaged header cannot ask for all memory.
const LARGEST: usize = 1 << 30;
/// Where the header has each number, and the name.
const CLUSTERS: usize = 12;
const ROOT: usize = 16;
const NAME: usize = 20;
/// Entries to write that a power cut may have left: how many, and for each a cluster, a place in it and
/// the entry.
const NOTED: usize = 52;
const MOST_NOTED: u32 = 3;
const NOTE: usize = 8 + ENTRY;
/// In the table: no use, and the end of a chain.
const FREE: u32 = 0;
const LAST: u32 = u32::MAX;
/// The program that the BIOS starts.
pub const START: &str = "system/start";

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Kind {
    File = 1,
    Folder = 2,
}

/// A file or a folder in its folder.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Entry {
    pub kind: Kind,
    pub program: bool,
    /// Bytes in a file.
    pub size: u32,
    /// Seconds since 1995 began.
    pub date: u32,
    pub name: String,
    cluster: u32,
    /// Where on the disk the entry is.
    at: usize,
}

/// The contents of a disk.
#[derive(Clone, Debug)]
pub struct Disk {
    data: Vec<u8>,
}

impl Disk {
    /// An empty disk of so many bytes.
    pub fn new(size: usize, name: &str) -> Result<Disk, String> {
        let clusters = size / CLUSTER;
        let own = (BLOCK + clusters * 4).div_ceil(CLUSTER);
        if clusters <= own {
            return Err(format!("{size} bytes are too few for a disk"));
        }
        if name.len() > 31 || name.contains('\0') {
            return Err(format!("{name:?} is not a name for a disk: use up to 31 bytes"));
        }
        let mut disk = Disk { data: vec![0; size] };
        disk.data[..MAGIC.len()].copy_from_slice(MAGIC);
        disk.put(8, VERSION);
        disk.put(CLUSTERS, clusters as u32);
        disk.put(ROOT, own as u32);
        disk.data[NAME..NAME + name.len()].copy_from_slice(name.as_bytes());
        (0..=own as u32).for_each(|cluster| disk.set_next(cluster, LAST));
        Ok(disk)
    }

    /// The disk in an image. It may be shorter than the disk, if what is missing is all 0.
    pub fn open(mut data: Vec<u8>) -> Result<Disk, String> {
        if !data.starts_with(MAGIC) || data.len() < BLOCK {
            return Err("this is not a disk of Slime Station 1".into());
        }
        let long = |at: usize| u32::from_le_bytes(data[at..at + 4].try_into().expect("4 bytes"));
        if long(8) != VERSION {
            return Err(format!("the disk has format {}, and this knows only {VERSION}", long(8)));
        }
        let size = long(CLUSTERS) as usize * CLUSTER;
        if size > LARGEST {
            return Err(format!("the disk has {size} bytes, and this takes up to {LARGEST}"));
        }
        data.resize(data.len().max(size), 0);
        let mut disk = Disk { data };
        disk.make_noted_changes()?;
        disk.check()?;
        Ok(disk)
    }

    /// The whole disk.
    pub fn data(&self) -> &[u8] {
        &self.data
    }

    /// The disk without the zeros at its end, which [`Disk::open`] puts back.
    pub fn image(&self) -> &[u8] {
        let end = self.data.iter().rposition(|&byte| byte != 0).map_or(0, |last| last + 1);
        &self.data[..end.next_multiple_of(BLOCK)]
    }

    /// The disk on a cartridge: it ends where its last file does, and has no room for more. It starts at
    /// the first whole block after the cartridge's program.
    pub fn onto_cartridge(&self, program: &[u8]) -> Vec<u8> {
        let mut small = self.clone();
        let used = (0..self.clusters()).rfind(|cluster| self.next(*cluster) != FREE).unwrap_or(0) + 1;
        small.put(CLUSTERS, used);
        small.data.truncate(used as usize * CLUSTER);
        let mut cartridge = program.to_vec();
        cartridge.resize(program.len().next_multiple_of(BLOCK), 0);
        cartridge.extend(small.data);
        cartridge
    }

    /// Bytes that no file and no folder uses.
    pub fn free(&self) -> usize {
        (0..self.clusters()).filter(|cluster| self.next(*cluster) == FREE).count() * CLUSTER
    }

    /// What is in a folder, by name. The outermost folder is "".
    pub fn list(&self, path: &str) -> Result<Vec<Entry>, String> {
        let mut entries = self.entries(self.folder(path)?);
        entries.sort_by(|a, b| a.name.cmp(&b.name));
        Ok(entries)
    }

    /// The bytes of a file.
    pub fn read(&self, path: &str) -> Result<Vec<u8>, String> {
        let entry = self.find(path)?.ok_or(format!("there is no `{path}` on the disk"))?;
        if entry.kind == Kind::Folder {
            return Err(format!("`{path}` is a folder"));
        }
        let mut bytes: Vec<u8> = self
            .chain(entry.cluster)
            .iter()
            .flat_map(|&cluster| &self.data[place(cluster)..][..CLUSTER])
            .copied()
            .collect();
        bytes.truncate(entry.size as usize);
        Ok(bytes)
    }

    /// Write a file, in place of one that has its name, and make the folders it is in.
    pub fn write(&mut self, path: &str, bytes: &[u8], program: bool, date: u32) -> Result<(), String> {
        let (folders, name) = path.rsplit_once('/').unwrap_or(("", path));
        check_name(name)?;
        let folder = self.make_folders(folders, date)?;
        let old = self.entries(folder).into_iter().find(|entry| entry.name == name);
        if old.as_ref().is_some_and(|old| old.kind == Kind::Folder) {
            return Err(format!("`{path}` is a folder"));
        }
        let cluster = if bytes.is_empty() { 0 } else { self.store(bytes)? };
        let at = match &old {
            Some(old) => old.at,
            None => self.unused_entry(folder)?,
        };
        let (size, name) = (bytes.len() as u32, name.into());
        self.put_entry(&Entry { kind: Kind::File, program, size, date, name, cluster, at });
        self.release(old.map_or(0, |old| old.cluster));
        Ok(())
    }

    /// Make a folder and those it is in, unless they exist.
    pub fn make_folder(&mut self, path: &str, date: u32) -> Result<(), String> {
        self.make_folders(path, date).map(|_| ())
    }

    /// Remove a file, or a folder with all that is in it.
    pub fn remove(&mut self, path: &str) -> Result<(), String> {
        let entry = self.find(path)?.ok_or(format!("there is no `{path}` on the disk"))?;
        self.data[entry.at..entry.at + ENTRY].fill(0);
        self.release_all(&entry);
        Ok(())
    }

    fn release_all(&mut self, entry: &Entry) {
        if entry.kind == Kind::Folder {
            self.entries(entry.cluster).iter().for_each(|inner| self.release_all(inner));
        }
        self.release(entry.cluster);
    }

    /// Write the entries that the header still has.
    fn make_noted_changes(&mut self) -> Result<(), String> {
        let count = self.get(NOTED);
        if count > MOST_NOTED {
            return Err(format!("the disk's header is damaged: it has {count} changes to make"));
        }
        for note in (0..count as usize).map(|number| NOTED + 4 + number * NOTE) {
            let (cluster, at) = (self.get(note), self.get(note + 4) as usize);
            if cluster >= self.clusters() || at % ENTRY != 0 || at >= CLUSTER {
                return Err(format!("the disk's header is damaged: it has a change to cluster {cluster}, byte {at}"));
            }
            self.data.copy_within(note + 8..note + NOTE, place(cluster) + at);
        }
        self.put(NOTED, 0);
        Ok(())
    }

    /// Whether every chain ends, belongs to one entry and stays on the disk.
    fn check(&self) -> Result<(), String> {
        let count = self.clusters();
        let own = (BLOCK + count as usize * 4).div_ceil(CLUSTER);
        if count as usize <= own {
            return Err("the disk's header is damaged: it has too few clusters".into());
        }
        let mut used = vec![false; count as usize];
        used[..own].fill(true);
        let mut folders = vec![(String::new(), self.get(ROOT))];
        let mut claim = |path: &str, mut cluster: u32| loop {
            match used.get_mut(cluster as usize) {
                Some(used) if !*used => *used = true,
                _ => {
                    return Err(format!(
                        "the disk is damaged: `/{path}` leads to cluster {cluster}, which is not its own"
                    ));
                }
            }
            cluster = self.next(cluster);
            if cluster == LAST {
                return Ok(());
            }
        };
        claim("", self.get(ROOT))?;
        while let Some((path, cluster)) = folders.pop() {
            for at in self.entry_places(cluster) {
                let Some(entry) =
                    self.entry(at).map_err(|problem| format!("the disk is damaged: `/{path}` {problem}"))?
                else {
                    continue;
                };
                let path = if path.is_empty() { entry.name.clone() } else { format!("{path}/{}", entry.name) };
                if entry.cluster != 0 || entry.kind == Kind::Folder {
                    claim(&path, entry.cluster)?;
                }
                let held = if entry.cluster == 0 { 0 } else { self.chain(entry.cluster).len() * CLUSTER };
                if entry.kind == Kind::File && entry.size as usize > held {
                    return Err(format!("the disk is damaged: `/{path}` has {} bytes in {held}", entry.size));
                }
                if entry.kind == Kind::Folder {
                    folders.push((path, entry.cluster));
                }
            }
        }
        Ok(())
    }

    fn clusters(&self) -> u32 {
        self.get(CLUSTERS)
    }

    fn get(&self, at: usize) -> u32 {
        u32::from_le_bytes(self.data[at..at + 4].try_into().expect("4 bytes"))
    }

    fn put(&mut self, at: usize, value: u32) {
        self.data[at..at + 4].copy_from_slice(&value.to_le_bytes());
    }

    fn next(&self, cluster: u32) -> u32 {
        self.get(BLOCK + cluster as usize * 4)
    }

    fn set_next(&mut self, cluster: u32, next: u32) {
        self.put(BLOCK + cluster as usize * 4, next);
    }

    /// The clusters of a chain.
    fn chain(&self, first: u32) -> Vec<u32> {
        let mut chain = Vec::new();
        let mut cluster = first;
        while cluster != 0 && cluster != LAST {
            chain.push(cluster);
            cluster = self.next(cluster);
        }
        chain
    }

    /// Put bytes into free clusters. Returns the first.
    fn store(&mut self, bytes: &[u8]) -> Result<u32, String> {
        let free = (0..self.clusters()).filter(|cluster| self.next(*cluster) == FREE);
        let clusters: Vec<u32> = free.take(bytes.len().div_ceil(CLUSTER)).collect();
        if clusters.len() * CLUSTER < bytes.len() {
            return Err(format!("the disk is full: {} bytes are free, and this needs {}", self.free(), bytes.len()));
        }
        for (index, (&cluster, part)) in clusters.iter().zip(bytes.chunks(CLUSTER)).enumerate() {
            let to = &mut self.data[place(cluster)..][..CLUSTER];
            to.fill(0);
            to[..part.len()].copy_from_slice(part);
            self.set_next(cluster, clusters.get(index + 1).copied().unwrap_or(LAST));
        }
        Ok(clusters[0])
    }

    fn release(&mut self, first: u32) {
        self.chain(first).into_iter().for_each(|cluster| self.set_next(cluster, FREE));
    }

    /// Where the entries of a folder are, used or not.
    fn entry_places(&self, folder: u32) -> impl Iterator<Item = usize> + use<> {
        self.chain(folder)
            .into_iter()
            .flat_map(|cluster| (0..CLUSTER / ENTRY).map(move |at| place(cluster) + at * ENTRY))
    }

    /// The entry at a place of the disk, or `None` if it is unused.
    fn entry(&self, at: usize) -> Result<Option<Entry>, String> {
        let bytes = &self.data[at..at + ENTRY];
        let kind = match (bytes[0], bytes[1]) {
            (0, 0) => return Ok(None),
            (1, 0) => Kind::File,
            (2, 0) => Kind::Folder,
            _ => return Err("has an entry that is neither a file nor a folder".into()),
        };
        let end = bytes[16..].iter().position(|&byte| byte == 0).ok_or("has a name that does not end")?;
        let name = std::str::from_utf8(&bytes[16..16 + end]).map_err(|_| "has a name that is not UTF-8")?;
        check_name(name)?;
        let (cluster, size, date) = (self.get(at + 4), self.get(at + 8), self.get(at + 12));
        Ok(Some(Entry { kind, program: bytes[2] & 1 != 0, size, date, name: name.into(), cluster, at }))
    }

    fn put_entry(&mut self, entry: &Entry) {
        let to = &mut self.data[entry.at..entry.at + ENTRY];
        to.fill(0);
        to[0] = entry.kind as u8;
        to[2] = entry.program.into();
        to[16..16 + entry.name.len()].copy_from_slice(entry.name.as_bytes());
        for (offset, value) in [(4, entry.cluster), (8, entry.size), (12, entry.date)] {
            self.put(entry.at + offset, value);
        }
    }

    /// What is in the folder that starts at a cluster. The disk was checked when it was opened.
    fn entries(&self, folder: u32) -> Vec<Entry> {
        self.entry_places(folder).filter_map(|at| self.entry(at).ok()?).collect()
    }

    fn unused_entry(&mut self, folder: u32) -> Result<usize, String> {
        if let Some(at) = self.entry_places(folder).find(|&at| self.data[at] == 0) {
            return Ok(at);
        }
        let new = self.store(&[0; CLUSTER])?;
        self.set_next(*self.chain(folder).last().expect("a folder has a cluster"), new);
        Ok(place(new))
    }

    fn find(&self, path: &str) -> Result<Option<Entry>, String> {
        let (folder, name) = path.rsplit_once('/').unwrap_or(("", path));
        let folder = self.folder(folder)?;
        Ok(self.entries(folder).into_iter().find(|entry| entry.name == name))
    }

    /// The first cluster of a folder.
    fn folder(&self, path: &str) -> Result<u32, String> {
        let mut folder = self.get(ROOT);
        for name in path.split('/').filter(|_| !path.is_empty()) {
            let entry = self.entries(folder).into_iter().find(|entry| entry.name == name);
            folder = match entry {
                Some(entry) if entry.kind == Kind::Folder => entry.cluster,
                Some(_) => return Err(format!("`{name}` in `{path}` is a file, not a folder")),
                None => return Err(format!("there is no folder `{path}` on the disk")),
            };
        }
        Ok(folder)
    }

    fn make_folders(&mut self, path: &str, date: u32) -> Result<u32, String> {
        let mut folder = self.get(ROOT);
        for name in path.split('/').filter(|_| !path.is_empty()) {
            check_name(name)?;
            let entry = self.entries(folder).into_iter().find(|entry| entry.name == name);
            folder = match entry {
                Some(entry) if entry.kind == Kind::Folder => entry.cluster,
                Some(_) => return Err(format!("`{name}` in `{path}` is a file, not a folder")),
                None => {
                    let cluster = self.store(&[0; CLUSTER])?;
                    let at = self.unused_entry(folder)?;
                    let (kind, name) = (Kind::Folder, name.into());
                    self.put_entry(&Entry { kind, program: false, size: 0, date, name, cluster, at });
                    cluster
                }
            };
        }
        Ok(folder)
    }
}

/// Where a cluster starts on the disk.
fn place(cluster: u32) -> usize {
    cluster as usize * CLUSTER
}

fn check_name(name: &str) -> Result<(), String> {
    let good = (1..=111).contains(&name.len()) && !name.contains('/') && !name.bytes().any(|byte| byte < 32);
    if good && !matches!(name, "." | "..") {
        return Ok(());
    }
    Err(format!("{name:?} is not a name: use 1 to 111 bytes without `/`, and not `.` or `..`"))
}
