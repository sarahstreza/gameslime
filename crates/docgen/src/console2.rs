//! Game Slime 2's instruction set.

use crate::{Reference, Row, Section};
use slime_core2::isa::{self, Half, Op, Tail};

pub fn reference() -> Reference {
    let section = |section: &isa::Section| Section {
        title: section.title,
        note: section.note,
        rows: section.ops.iter().map(row).collect(),
    };
    Reference { operands: "Register byte, then words", sections: isa::SECTIONS.iter().map(section).collect() }
}

fn row(op: &Op) -> Row {
    let half = |half| match half {
        Half::Zero => '0',
        Half::R(letter) | Half::P(letter) => letter,
        Half::Count => 'n',
    };
    let (hi, lo) = op.form.regs;
    let mut operands = vec![format!("`{}{}`", half(hi), half(lo))];
    operands.extend(match op.form.tail {
        Tail::None => vec![],
        Tail::Word => vec!["`nn`".into()],
        Tail::Offset | Tail::Count => vec!["`n`".into()],
        Tail::Long | Tail::Address | Tail::Float => vec!["`low`".into(), "`high`".into()],
        Tail::Reg(third) => vec![format!("`{}`", half(third))],
    });
    let mut bytes = [0; isa::LONGEST];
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
