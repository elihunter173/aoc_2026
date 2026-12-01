import "input.txt" as input : Str
import "sample.txt" as sample : Str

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
	echo!("Part 1: ${part1(input).to_str()}\n")
	echo!("Part 2: ${part2(input).to_str()}\n")
	Ok({})
}

expect part1(sample) == 186276
expect part1(input) == 261880080

expect part2(sample) == 193050
expect part2(sample) == 80366627
