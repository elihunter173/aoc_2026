import "input.txt" as input : Str

offset_of : U8 -> U8
offset_of = |c| {
	match c {
		'r' => 0
		'o' => 1
		'y' => 2
		'g' => 3
		'b' => 4
		'v' => 5
		_ => crash "invalid input"
	}
}

distance_between : U8, U8 -> U64
distance_between = |offset, next_offset| {
	if next_offset > offset {
		U8.to_u64(next_offset - offset)
	} else {
		U8.to_u64(next_offset + 6 - offset)
	}
}

part1 : Str -> U64
part1 = |program| {
	program.iter_utf8().fold(
		{ offset: 0, traveled: 0.U64 },
		|robot, c| {
			next_offset = offset_of(c)
			distance = distance_between(robot.offset, next_offset)
			{ offset: next_offset, traveled: robot.traveled + distance.to_u64() }
		},
	)
		.traveled
}

pluck_color = |cnt_program, offset| {
	for i in (1..=6).iter_rev() {
		next_offset = (offset + i) % 6
		match cnt_program.get(next_offset) {
			Ok(cnt) => return (cnt_program.remove(next_offset), next_offset, cnt)
			Err(KeyNotFound) => {}
		}
	}
	crash "cannot call with empty program"
}

# So the trick with this part is in the rearranged program, each color will
# always appear in a single bunch. And then you always take the next biggest
# one you can, which is just starting from your index and then going back.
part2 : Str -> U64
part2 = |program| {
	# Let's just simplify the program into a bunch of counts
	var $cnt_program = program.iter_utf8().fold(Dict.empty(), |dict, c| dict.update(offset_of(c), |cnt| Ok((cnt ?? 0.U64) + 1)))

	var $robot = { offset: 0, traveled: 0.U64 }
	while !$cnt_program.is_empty() {
		($cnt_program, next_offset, cnt) = pluck_color($cnt_program, $robot.offset)
		# Travel to the color, and then to itself cnt - 1 times
		distance = distance_between($robot.offset, next_offset) + 6 * (cnt - 1)
		$robot = { offset: next_offset, traveled: $robot.traveled + distance.to_u64() }
	}

	$robot.traveled
}

main! = |_args| {
	echo!("Part 1: ${part1(input).to_str()}\n")
	echo!("Part 2: ${part2(input).to_str()}\n")

	Ok({})
}

expect part1("obbvb") == 16
expect part1("roygbv") == 11
expect part1("vbgyor") == 30
expect part1("vvvvvv") == 35

expect part2("rybryb") == 32
expect part2("vrvbvg") == 33
expect part2("groovyyoyo") == 55
expect part2("roygbvroygbvroygbv") == 103
