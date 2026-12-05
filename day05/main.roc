app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	# Stdout.line!("Part 2: ${part2(input).to_str()}")?
	Ok({})
}

part1 = |input| {
	buttons = Button.parse(input)
	possible_values = explore_values(buttons, 3, [], Dict.empty())
	for entry in possible_values.to_list().sort_by(|(k, _)| to_num(k)) {
		dbg entry
	}
	possible_values.keys().map(to_num).sum()
}

to_num = |s| {
	I64.from_str(s) ?? 0
}

from_num = |x| {
	I64.to_str(x)
}

to_octal = |num| {
	rec = |n, acc| {
		if n == 0 {
			acc
		} else {
			rec(n / 8, Str.concat((n % 8).to_str(), acc))
		}
	}
	if num == 0 {
		"0"
	} else {
		rec(num, "")
	}
}

Button := [
	Backspace,
	ToOctal,
	Multiply(I64),
	Divide(I64),
	Rewrite({ from : Str, to : Str }),
	Append(Str),
].{
	parse : Str -> List(Button)
	parse = |input| {
		input.trim().split_on(" ").map(
			|button| match button {
				"[bksp]" => Backspace
				"[oct]" => ToOctal
				"[*${a}]" => Multiply(to_num(a))
				"[/${a}]" => Divide(to_num(a))
				"[${a}->${b}]" => Rewrite({ from: a, to: b })
				"[${a}]" => Append(a)
				_ => crash "invalid button: ${Str.inspect(button)}"
			},
		)
	}

	apply : Button, Str -> Str
	apply = |button, s| {
		match button {
			Backspace => if s.count_utf8_bytes() <= 1 {
				"0"
			} else {
				s.drop_last_bytes(1) ?? crash "ascii digits"
			}
			ToOctal => to_octal(to_num(s))
			Multiply(a) => from_num(to_num(s) * a)
			Divide(a) => from_num(to_num(s) / a)
			Rewrite({ from, to }) => s.replace_each(from, to)
			Append(a) => if s == "0" {
				a
			} else {
				Str.concat(s, a)
			}
		}
	}
}

explore_values = |buttons, num_presses, pressed, found| {
	if num_presses == 0 {
		found
	} else {
		buttons.fold(
			found,
			|set, btn| {
				next = pressed.append(btn)
				next_value = List.fold(next, "0", |s, b| Button.apply(b, s))
				new = Dict.update(
					set,
					next_value,
					|v| Ok(List.append(v ?? [], next)),
				)
				explore_values(buttons, num_presses - 1, next, new)
			},
		)
	}
}

test1 = |input, expected| {
	answer = part1(input)
	answer == expected
}

expect test1("[9] [*9] [/2] [1->9] [oct] [bksp]", 4268)

# part2 : Str -> U64
# part2 = |input| {}
