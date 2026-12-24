//! Game Slime's instruction set.

use crate::{Reference, Row, Section};
use slime_core::isa::{self, Half, Op, Tail};

pub fn reference() -> Reference {
    let section = |section: &isa::Section| Section {
        title: section.title,
        note: section.note,
        rows: section.ops.iter().map(row).collect(),
    };
    Reference { operands: "Bytes after the opcode", sections: isa::SECTIONS.iter().map(section).collect() }
}

fn row(op: &Op) -> Row {
    let half = |half| match half {
        Half::Zero => '0',
        Half::R(letter) | Half::W(letter) => letter,
    };
    let mut operands: Vec<String> = Vec::new();
    operands.extend(op.form.regs.map(|(hi, lo)| format!("`{}{}`", half(hi), half(lo))));
    let tail: &[&str] = match op.form.tail {
        Tail::None => &[],
        Tail::Byte => &["`n`"],
        Tail::Word => &["`lo`", "`hi`"],
        Tail::BankWord => &["`bank`", "`lo`", "`hi`"],
        Tail::Reg => &["`0B`"],
    };
    operands.extend(tail.iter().map(ToString::to_string));
    let mut bytes = [0; 4];
    bytes[..op.example.len()].copy_from_slice(op.example);
    Row {
        code: op.code,
        name: op.name,
        syntax: op.form.syntax,
        operands,
        cycles: op.cycles(),
        flags: op.flags,
        effect: op.effect,
        example: isa::disassemble(bytes).expect("examples decode"),
        encoded: op.example,
    }
}
