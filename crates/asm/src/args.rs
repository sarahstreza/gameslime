//! Arguments of macros, assets and instructions.

use crate::error::{Result, closest, problem};
use crate::lexer::{Token, to_text};

/// Split at commas, except inside brackets.
pub fn split(tokens: &[Token]) -> Result<Vec<&[Token]>> {
    if tokens.is_empty() {
        return Ok(Vec::new());
    }
    let mut depth = 0;
    let parts: Vec<_> = tokens
        .split(|token| {
            match token {
                Token::Symbol("(" | "[") => depth += 1,
                Token::Symbol(")" | "]") => depth -= 1,
                _ => {}
            }
            depth == 0 && token.is(",")
        })
        .collect();
    if parts.iter().any(|part| part.is_empty()) {
        return problem(
            format!("a value is missing next to a comma in `{}`", to_text(tokens)),
            "add the value or remove the comma",
        );
    }
    Ok(parts)
}

/// The name and value of `name=value`.
pub fn named(tokens: &[Token]) -> Option<(&str, &[Token])> {
    match tokens {
        [Token::Name(name), Token::Symbol("="), value @ ..] => Some((name, value)),
        _ => None,
    }
}

/// Match arguments to parameters: first those in order, then those by name.
pub fn assign<'t>(what: &str, params: &[&str], tokens: &'t [Token]) -> Result<Vec<Option<&'t [Token]>>> {
    let list = || if params.is_empty() { "it takes none".into() } else { format!("it takes: {}", params.join(", ")) };
    let mut values = vec![None; params.len()];
    let mut by_name = false;
    for (i, part) in split(tokens)?.into_iter().enumerate() {
        let (index, value) = match named(part) {
            Some((name, value)) => {
                by_name = true;
                let Some(index) = params.iter().position(|param| *param == name) else {
                    let fix = closest(name, params.iter().copied())
                        .map_or_else(list, |param| format!("did you mean `{param}=`?"));
                    return problem(format!("`{what}` has no parameter `{name}`"), fix);
                };
                if value.is_empty() {
                    return problem(format!("`{name}=` has no value"), "add the value after `=`");
                }
                (index, value)
            }
            None if by_name => {
                return problem(
                    format!("`{}` comes after an argument given by name", to_text(part)),
                    "put arguments without a name first, or name this one too",
                );
            }
            None if i >= params.len() => return problem(format!("too many arguments for `{what}`"), list()),
            None => (i, part),
        };
        if values[index].replace(value).is_some() {
            return problem(format!("`{}` is given twice", params[index]), "remove one of them");
        }
    }
    Ok(values)
}
