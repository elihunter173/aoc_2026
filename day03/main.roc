# I had to switch to a platform because evaluating my solution at compile time was too slow...
app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

Pos : { x : I64, y : I64 }

Field := { height : I64, width : I64, trees : Set(Pos) }.{
	parse : Str -> Field
	parse = |input| {
		input
			.split_on("\n")
			.fold_with_index(
				{ width: 0, height: 0, trees: Set.empty() },
				|field, line, row| {
					y = row.to_i64_try() ?? crash "x overflow"
					trees = line.iter_utf8().with_index().fold(
						field.trees,
						|set, (column, c)| {
							x = column.to_i64_try() ?? crash "x overflow"
							match c {
								'#' => set.insert({ x, y })
								'.' => set
								_ => crash "malformed input"
							}
						},
					)
					width = field.width.max(line.count_utf8_bytes().to_i64_try() ?? crash "overflow")
					height = y + 1
					{ width, height, trees }
				},
			)
	}
}

make_square = |ul, ur| {
	d = { x: ur.x - ul.x, y: ur.y - ul.y }
	ll = { x: ul.x - d.y, y: ul.y + d.x }
	lr = { x: ul.x + d.x - d.y, y: ul.y + d.y + d.x }
	{ ul, ur, ll, lr }
}

solve = |input, mode| {
	field = Field.parse(input)
	var $count = 0
	for tree in field.trees {
		for x in (tree.x + 1)..<field.width {
			y_range = match mode {
				Part1 => tree.y..=tree.y
				Part2 => tree.y..<field.height
			}
			for y in y_range {
				# The tree is ul
				{ ul: _, ur, ll, lr } = make_square(tree, { x, y })
				if [ur, ll, lr].all(|pos| field.trees.contains(pos)) {
					$count = $count + 1
				}
			}
		}
	}
	$count
}

part1 : Str -> U64
part1 = |input| solve(input, Part1)

part2 : Str -> U64
part2 = |input| solve(input, Part2)

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?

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

expect part2(
	\\#...#
	\\.....
	\\.....
	\\.....
	\\#...#
) == 1
expect part2(
	\\.#...
	\\....#
	\\.....
	\\#....
	\\...#.
) == 1
expect part2(
	\\..#..
	\\.....
	\\#...#
	\\.....
	\\..#..
) == 1
expect part2(
	\\....#..
	\\.......
	\\#......
	\\.......
	\\......#
	\\.......
	\\..#....
) == 1

expect part2(
	\\#..#..#
	\\.......
	\\.......
	\\#..#..#
	\\.......
	\\.......
	\\#..#..#
) == 6

expect part2(
	\\..#....
	\\....#..
	\\.#....#
	\\...#...
	\\#....#.
	\\..#....
	\\....#..
) == 6

expect part2(
	\\#.###
	\\.##.#
	\\##.##
	\\.#.#.
	\\.##.#
) == 5

expect part2(
	\\#######
	\\#######
	\\#######
	\\#######
	\\#######
	\\#######
	\\#######
) == 196
