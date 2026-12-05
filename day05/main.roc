app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?
	Ok({})
}

part1 = |input| {
	buttons = Button.parse(input)
	possible_values = explore_values(buttons, Limited({ presses: 3 }), "0", Dict.empty())
	possible_values.keys().map(to_num).sum()
}

part2 = |input| {
	buttons = Button.parse(input)
	possible_values = explore_values(buttons, Unlimited, "0", Dict.empty())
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
		next_value = match button {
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
		if next_value.count_utf8_bytes() > 4 {
			s
		} else {
			next_value
		}
	}
}

explore_values = |buttons, limit, value, explored| {
	if limit == Limited({ presses: 0 }) {
		return explored
	}

	next_limit = match limit {
		Limited({ presses }) => Limited({ presses: presses - 1 })
		Unlimited => Unlimited
	}

	buttons.fold(
		explored,
		|found, btn| {
			next_value = btn.apply(value)
			match found.get(next_value) {
				Err(KeyNotFound) => explore_values(buttons, next_limit, next_value, found.insert(next_value, [next_limit]))
				Ok(limits) if !limits.contains(next_limit) => explore_values(buttons, next_limit, next_value, found.insert(next_value, limits.append(next_limit)))
				Ok(_) => found
			}
		},
	)
}

expect part1("[9] [*9] [/2] [1->9] [oct] [bksp]") == 4268
expect part2("[9] [*9] [/2] [1->9] [oct] [bksp]") == 35332647
