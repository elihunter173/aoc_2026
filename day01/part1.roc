import "input.txt" as input : Str

main! = |_args| {
	# TODO: How do I make this lazy
	# Get rid of the trailing whitespace
	nums = input.trim_end().split_on("\n").map_try(U64.from_str) ?? crash "I don't think there should be bad numbers"
	counts = List.fold(
		nums,
		Dict.empty(),
		|dict, num| {
			Dict.update(
				dict,
				num,
				|slot| match slot {
					Err(Missing) => Ok(1.U64)
					Ok(v) => Ok(v + 1)
				},
			)
		},
	)

	num_values = 3
	biggest_nums = Dict.fold(
		counts,
		[],
		|biggest, num, cnt| {
			# Check out the smallest element
			match biggest.get(num_values - 1) {
				Err(OutOfBounds) => biggest.append((num, cnt))
				Ok((_n, c)) => if c < cnt {
					(biggest.replace(num_values - 1, (num, cnt)) ?? crash "just checked").list
				} else {
					biggest
				}
			}
				|> List.sort_by_reversed(|(_n, c)| c)
		},
	)

	answer = biggest_nums.fold(1, |acc, (num, _cnt)| acc * num)
	echo!(answer.to_str())
	Ok({})
}
