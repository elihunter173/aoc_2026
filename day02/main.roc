app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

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
	program.iter_utf8().map(offset_of).fold(
		{ offset: 0, traveled: 0.U64 },
		|robot, next_offset| {
			distance = distance_between(robot.offset, next_offset)
			{ offset: next_offset, traveled: robot.traveled + distance }
		},
	).traveled
}

# So the trick with this part is in the rearranged program, each color will
# always appear in a single bunch and exactly in the order rvbgyo. This is
# because you start from r, so if there's an r it's handled and no other color
# will travel to it. Otherwise you go to v and so on.
#
# XXX: I'm pretty sure there's an even more clever solution. Along the lines of
# program.len() * 6 - number of times a unique non-r characters appear.
part2 : Str -> U64
part2 = |program| {
	# Let's just simplify the program into a bunch of counts
	counts = program.iter_utf8().map(offset_of).fold(
		Dict.empty(),
		|dict, next_offset| {
			dict.update(next_offset, |cnt| Ok((cnt ?? 0.U64) + 1))
		},
	)

	[0, 5, 4, 3, 2, 1].iter().fold(
		{ offset: 0, traveled: 0.U64 },
		|robot, next_offset| {
			match counts.get(next_offset) {
				Ok(cnt) => {
					# Travel to the color, and then to itselt cnt - 1 times
					distance = distance_between(robot.offset, next_offset) + 6 * (cnt - 1)
					{ offset: next_offset, traveled: robot.traveled + distance }
				}
				Err(KeyNotFound) => robot
			}
		},
	).traveled
}

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?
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
