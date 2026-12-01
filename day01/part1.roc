import "input.txt" as input : Str

main! = |_args| {
	nums = input
		.trim_end()
		.split_on("\n")
		.map_try(U64.from_str) ?? crash "malformatted input"

	# The formatter desparately wants to put args on different lines, but it's so ugly...
	counts = nums.fold(Dict.empty(), |dict, num| {
		dict.update(num, |count| Ok((count ?? 0.U64) + 1))
	})

	top3 = counts.fold([], |freq, num, cnt| {
		freq.append((num, cnt))
			.sort_by_reversed(|(_n, c)| c)
			.take_first(3)
	})

	answer = top3.fold(1, |acc, (num, _cnt)| acc * num)
	echo!(answer.to_str())

	Ok({})
}
