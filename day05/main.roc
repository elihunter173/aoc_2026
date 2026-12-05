app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

to_i64 = |s| I64.from_str(s) ?? crash "invalid number: ${Str.inspect(s)}"

# I can't believe the stdlib doesn't include any number formatting
to_octal = |num| {
	rec = |n, acc| if n == 0 {
		acc
	} else {
		rec(n / 8, Str.concat((n % 8).to_str(), acc))
	}
	if (num == 0) "0" else rec(num, "")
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
				"[*${a}]" => Multiply(to_i64(a))
				"[/${a}]" => Divide(to_i64(a))
				"[${a}->${b}]" => Rewrite({ from: a, to: b })
				"[${a}]" => Append(a)
				_ => crash "invalid button: ${Str.inspect(button)}"
			},
		)
	}

	apply : Button, Str -> Str
	apply = |button, s| {
		next_value = match button {
			Backspace if s.count_utf8_bytes() <= 1 => "0"
			Backspace => s.drop_last_bytes(1) ?? crash "ascii digits are all one byte"
			ToOctal => to_octal(to_i64(s))
			Multiply(a) => I64.to_str(to_i64(s) * a)
			Divide(a) => I64.to_str(to_i64(s) / a)
			Rewrite({ from, to }) => s.replace_each(from, to)
			Append(a) if s == "0" => a
			Append(a) => Str.concat(s, a)
		}
		if (next_value.count_utf8_bytes() > 4) s else next_value
	}
}

explore_values : List(Button), U64 -> Set(Str)
explore_values = |buttons, limit| {
	var $to_explore = Set.single("0")
	var $found = $to_explore
	var $pressed = 0
	while !$to_explore.is_empty() and $pressed < limit {
		$to_explore = $to_explore.join_map(
			|s| buttons.iter()
				|> Iter.map(|btn| btn.apply(s))
				|> Iter.drop_if(|next| $found.contains(next))
				|> Set.from_iter,
		)
		$found = $found.union($to_explore)
		$pressed = $pressed + 1
	}
	$found
}

solve = |input, limit| {
	buttons = Button.parse(input)
	possible_values = explore_values(buttons, limit)
	possible_values.iter().map(to_i64).sum()
}

part1 = |input| solve(input, 3)

part2 = |input| solve(input, 1_000_000)

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?
	Ok({})
}

expect part1("[9] [*9] [/2] [1->9] [oct] [bksp]") == 4268
expect part2("[9] [*9] [/2] [1->9] [oct] [bksp]") == 35332647
