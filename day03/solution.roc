# I had to switch to a platform because evaluating my solution at compile time was too slow...
app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

# We count the top left as x=0 y=0 and top right as x=0 y=N
Tile : { x : I64, y : I64, kind : [Tree, Grass] }

field_tiles : Str -> ({ x : I64, y : I64 }, List(Tile))
field_tiles = |input| {
	tiles = input
		.split_on("\n")
		.map_with_index(
			|line, row| {
				y = row.to_i64_try() ?? crash "overflow"
				line.to_utf8().map_with_index(
					|c, column| {
						x = column.to_i64_try() ?? crash "overflow"
						match c {
							'.' => { x, y, kind: Grass }
							'#' => { x, y, kind: Tree }
							_ => crash "malformed input"
						}
					},
				)
			},
		)
		.join()
	field = tiles.last().map_ok(|tile| { x: tile.x, y: tile.y }) ?? crash "empty input"
	(field, tiles)
}

Pos : { x : I64, y : I64 }

Offset : { x : I64, y : I64 }

Machines : {
	# Seen top left
	ones : List({ ul : Pos }),
	# Seen upper left and upper right
	twos : List({ ul : Pos, side : Offset }),
	# Seen upper left, upper right, and lower left
	threes : List({ ul : Pos, side : Offset }),
	# Seen the whole square
	fours : I64,
}

step_one = |machine, tile, field, mode| {
	match mode {
		Part1 => {
			# We've passed this row so there's no possibility for it anymore
			if (tile.y > machine.ul.y) return Abandon
			# We cannot physically fit in another square
			if (tile.x - machine.ul.x > field.y - machine.ul.y) return Abandon
			# XXX: If we knew the size of the field, then we could abandon overly wide matches near the bottom here
			match tile.kind {
				Tree => Fork
				Grass => Remain
			}
		}
		Part2 => {
			match tile.kind {
				Tree => {
					offset = { x: tile.x - machine.ul.x, y: tile.y - machine.ul.y }
					far_point = { x: machine.ul.x + offset.x - offset.y, y: machine.ul.y + offset.y + offset.x }
					if 0 <= far_point.x and far_point.x <= field.x and 0 <= far_point.y and far_point.y <= field.y {
						Fork
					} else {
						Remain
					}
				}
				Grass => Remain
			}
		}
	}
}

step_two = |machine, tile| {
	dbg { x: machine.ul.x - machine.side.y, y: machine.ul.y + machine.side.x }
	if tile.x == machine.ul.x - machine.side.y and tile.y == machine.ul.y + machine.side.x {
		match tile.kind {
			Tree => Advance
			Grass => Abandon
		}
	} else {
		Remain
	}
}

step_three = |machine, tile| {
	test_x = machine.ul.x + machine.side.x - machine.side.y
	test_y = machine.ul.y + machine.side.y + machine.side.x
	dbg { x: test_x, y: test_y }
	if tile.x == machine.ul.x + machine.side.x - machine.side.y and tile.y == machine.ul.y + machine.side.y + machine.side.x {
		match tile.kind {
			Tree => Advance
			Grass => Abandon
		}
	} else {
		Remain
	}
}

Mode : [Part1, Part2]

solve : Str, Mode -> I64
solve = |input, mode| {
	(field, tiles) = field_tiles(input)
	mach = tiles.fold(
		{ ones: [], twos: [], threes: [], fours: 0 },
		|machines, tile| {
			dbg machines

			new_ones = match tile.kind {
				Tree => [{ ul: { x: tile.x, y: tile.y } }]
				Grass => []
			}

			ones = machines.ones.fold(
				{ keep: [], advance: [] },
				|{ keep, advance }, machine| {
					match step_one(machine, tile, field, mode) {
						Remain => { keep: keep.append(machine), advance }
						Fork => {
							offset = { x: tile.x - machine.ul.x, y: tile.y - machine.ul.y }
							new_machine = { ul: machine.ul, side: offset }
							{ keep: keep.append(machine), advance: advance.append(new_machine) }
						}
						Abandon => { keep, advance }
					}
				},
			)

			twos = machines.twos.fold(
				{ keep: [], advance: [] },
				|{ keep, advance }, machine| {
					match step_two(machine, tile) {
						Remain => { keep: keep.append(machine), advance }
						Advance => { keep, advance: advance.append(machine) }
						Abandon => { keep, advance }
					}
				},
			)

			threes = machines.threes.fold(
				{ keep: [], advance: 0 },
				|{ keep, advance }, machine| {
					match step_three(machine, tile) {
						Remain => { keep: keep.append(machine), advance }
						Advance => { keep, advance: advance + 1 }
						Abandon => { keep, advance }
					}
				},
			)

			{
				ones: List.concat(ones.keep, new_ones),
				twos: List.concat(twos.keep, ones.advance),
				threes: List.concat(threes.keep, twos.advance),
				fours: machines.fours + threes.advance,
			}
		},
	)
	dbg mach
	mach.fours
}

part1 = |input| solve(input, Part1)

part2 = |input| {
	answer = solve(input, Part2)
	dbg (answer, input)
	answer
}

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?

	Ok({})
}

# expect part1(
# 	\\#...#
# 	\\.....
# 	\\.....
# 	\\.....
# 	\\#...#
# ) == 1
# expect part1(
# 	\\.#..#
# 	\\.....
# 	\\.....
# 	\\.#..#
# 	\\.....
# ) == 1
# expect part1(
# 	\\.....
# 	\\.....
# 	\\.##..
# 	\\.##..
# 	\\.....
# ) == 1
# expect part1(
# 	\\#.###
# 	\\.##.#
# 	\\##.##
# 	\\.#.#.
# 	\\.##.#
# ) == 1
#
# expect part1(
# 	\\#..#
# 	\\.##.
# 	\\.##.
# 	\\#..#
# ) == 2
# expect part1(
# 	\\#...#
# 	\\.....
# 	\\..#.#
# 	\\.....
# 	\\#.#.#
# ) == 2
# expect part1(
# 	\\#...#..
# 	\\.......
# 	\\..#...#
# 	\\.......
# 	\\#...#..
# 	\\.......
# 	\\..#...#
# ) == 2
# expect part1(
# 	\\.##..
# 	\\.##.#
# 	\\.....
# 	\\#.##.
# 	\\..##.
# ) == 2
#
# expect part1(
# 	\\#.#.#
# 	\\.....
# 	\\#.#.#
# 	\\.....
# 	\\#.#.#
# ) == 5
#
# expect part1(
# 	\\#####
# 	\\#####
# 	\\#####
# 	\\#####
# 	\\#####
# ) == 30
#
# expect part2(
# 	\\#...#
# 	\\.....
# 	\\.....
# 	\\.....
# 	\\#...#
# ) == 1
# expect part2(
# 	\\.#...
# 	\\....#
# 	\\.....
# 	\\#....
# 	\\...#.
# ) == 1
expect part2(
	\\..#..
	\\.....
	\\#...#
	\\.....
	\\..#..
) == 1
# expect part2(
# 	\\....#..
# 	\\.......
# 	\\#......
# 	\\.......
# 	\\......#
# 	\\.......
# 	\\..#....
# ) == 1
#
# expect part2(
# 	\\#..#..#
# 	\\.......
# 	\\.......
# 	\\#..#..#
# 	\\.......
# 	\\.......
# 	\\#..#..#
# ) == 6
# expect part2(
# 	\\..#....
# 	\\...#...
# 	\\.#....#
# 	\\...#...
# 	\\#....#.
# 	\\..#....
# 	\\.......
# ) == 6
#
# expect part2(
# 	\\#.###
# 	\\.##.#
# 	\\##.##
# 	\\.#.#.
# 	\\.##.#
# ) == 5
#
# expect part2(
# 	\\#######
# 	\\#######
# 	\\#######
# 	\\#######
# 	\\#######
# 	\\#######
# 	\\#######
# ) == 196
