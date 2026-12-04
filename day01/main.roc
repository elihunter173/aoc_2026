app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

Desire : [Most, Least]

extreme : Str, U64, Desire -> U64
extreme = |contents, n, desire| {
	nums = contents
		.trim_end()
		.split_on("\n")
		.map_try(U64.from_str) ?? crash "malformatted input"

	# The formatter desparately wants to fold's args on different lines, but
	# it's so ugly that I manually reformat it
	counts = nums.fold(Dict.empty(), |dict, num| {
		dict.update(num, |count| Ok((count ?? 0.U64) + 1))
	})

	sort_by_desire = match desire {
		Most => |items, f| items.sort_by_reversed(f)
		Least => |items, f| items.sort_by(f)
	}
	top3 = counts.fold([], |freq, num, cnt| {
		freq.append((num, cnt))
			|> sort_by_desire(|(_n, c)| c)
			.take_first(n)
	})

	top3.fold(1, |acc, (num, _cnt)| acc * num)
}

part1 = |contents| extreme(contents, 3, Most)

part2 = |contents| extreme(contents, 3, Least)

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?
	Ok({})
}

import "sample.txt" as sample : Str

expect part1(sample) == 186276
expect part2(sample) == 193050
