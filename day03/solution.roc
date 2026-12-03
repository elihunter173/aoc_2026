import "input.txt" as input : Str

# We count the top left as x=0 y=0 and top right as x=0 y=N
Tile : { x : U64, y : U64, kind : [Tree, Grass] }

field_tiles : Str -> List(Tile)
field_tiles = |field|
	field
		.split_on("\n")
		.map_with_index(
			|line, y|
				line.to_utf8().map_with_index(
					|c, x| match c {
						'.' => { x, y, kind: Grass }
						'#' => { x, y, kind: Tree }
						_ => crash "malformed input"
					},
				),
		)
		.join()

Pos : { x : U64, y : U64 }

Machines : {
	# Seen top left
	ones : List({ ul : Pos }),
	# Seen upper left and upper right
	twos : List({ ul : Pos, side_length : U64 }),
	# Seen upper left, upper right, and lower left
	threes : List({ ul : Pos, side_length : U64 }),
	# Seen the whole square
	fours : U64,
}

step_one = |machine, tile| {
	# We've passed this row so there's no possibility for it anymore
	if (tile.y > machine.ul.y) return Abandon
	# XXX: If we knew the size of the field, then we could abandon overly wide matches near the bottom here
	match tile.kind {
		Tree => Fork
		Grass => Remain
	}
}

step_two = |machine, tile| {
	if tile.x == machine.ul.x and tile.y == machine.ul.y + machine.side_length {
		match tile.kind {
			Tree => Advance
			Grass => Abandon
		}
	} else {
		Remain
	}
}

step_three = |machine, tile| {
	if tile.x == machine.ul.x + machine.side_length and tile.y == machine.ul.y + machine.side_length {
		match tile.kind {
			Tree => Advance
			Grass => Abandon
		}
	} else {
		Remain
	}
}

part1 : Str -> U64
part1 = |field| {
	field_tiles(field).fold(
		{ ones: [], twos: [], threes: [], fours: 0 },
		|machines, tile| {
			new_ones = match tile.kind {
				Tree => [{ ul: { x: tile.x, y: tile.y } }]
				Grass => []
			}

			ones = machines.ones.fold(
				{ keep: [], advance: [] },
				|{ keep, advance }, machine| {
					match step_one(machine, tile) {
						Remain => { keep: keep.append(machine), advance }
						Fork => {
							new_machine = { ul: machine.ul, side_length: tile.x - machine.ul.x }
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
		.fours
}

main! = |_args| {
	echo!("Part 1: ${part1(input).to_str()}\n")

	Ok({})
}

expect part1(
	\\#...#
	\\.....
	\\.....
	\\.....
	\\#...#
) == 1
expect part1(
	\\.#..#
	\\.....
	\\.....
	\\.#..#
	\\.....
) == 1
expect part1(
	\\.....
	\\.....
	\\.##..
	\\.##..
	\\.....
) == 1
expect part1(
	\\#.###
	\\.##.#
	\\##.##
	\\.#.#.
	\\.##.#
) == 1

expect part1(
	\\#..#
	\\.##.
	\\.##.
	\\#..#
) == 2
expect part1(
	\\#...#
	\\.....
	\\..#.#
	\\.....
	\\#.#.#
) == 2
expect part1(
	\\#...#..
	\\.......
	\\..#...#
	\\.......
	\\#...#..
	\\.......
	\\..#...#
) == 2
expect part1(
	\\.##..
	\\.##.#
	\\.....
	\\#.##.
	\\..##.
) == 2

expect part1(
	\\#.#.#
	\\.....
	\\#.#.#
	\\.....
	\\#.#.#
) == 5

expect part1(
	\\#####
	\\#####
	\\#####
	\\#####
	\\#####
) == 30
