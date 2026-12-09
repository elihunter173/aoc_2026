app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

idx_of = |{ width, height }, { x, y }| {
	if (x < 0 or x >= width) return Err(OutOfBounds)
	if (y < 0 or y >= height) return Err(OutOfBounds)
	Ok(I64.to_u64_try(x + y * width) ?? crash "just checked")
}

get_at = |l, shape, pos| {
	idx = idx_of(shape, pos)?
	List.get(l, idx)
}

set_at = |l, shape, pos, v| {
	idx = idx_of(shape, pos)?
	List.set(l, idx, v)
}

Connected : [Yes, No, Maybe]

Cell : { up : Connected, down : Connected, left : Connected, right : Connected }

Grid := {
	width : I64,
	height : I64,
	horz : List(Connected),
	vert : List(Connected),
}.{
	horz_shape = |grid| { width: grid.width - 1, height: grid.height }
	vert_shape = |grid| { width: grid.width, height: grid.height - 1 }

	parse : Str -> Grid
	parse = |input| {
		lines = input.trim().split_on("\n")
		width_u64 = (lines.first() ?? "").count_utf8_bytes()
		height_u64 = lines.len()
		horz = List.repeat(Maybe, (width_u64 - 1) * height_u64)
		vert = List.repeat(Maybe, width_u64 * (height_u64 - 1))

		width = width_u64.to_i64_try() ?? crash "unreachable"
		height = height_u64.to_i64_try() ?? crash "unreachable"

		# input includes newlines
		input_shape = { width: width + 1, height }
		input_bytes = input.to_utf8()
		var $grid = { width, height, horz, vert }
		for y in 0..<height.to_i64_wrap() {
			for x in 0..<width.to_i64_wrap() {
				c = get_at(input_bytes, input_shape, { x, y }) ?? crash "must be in bounds"
				match char_to_cell.get(c) {
					Ok(cell) => {
						$grid = $grid.set({ x, y }, cell)
					}
					Err(_) => {}
				}
			}
		}
		$grid
	}

	set : Grid, _, Cell -> Grid
	set = |grid, pos, cell| {
		update = |connections, shape, pos, conn| match get_at(connections, shape, pos) ?? No {
			Maybe => set_at(connections, shape, pos, conn) ?? crash "invalid pos"
			c if c == conn => connections
			_ => crash "conflicting assignments"
		}
		vert = grid.vert
			|> update(grid.vert_shape(), { x: pos.x, y: pos.y - 1 }, cell.up)
			|> update(grid.vert_shape(), { x: pos.x, y: pos.y }, cell.down)
		horz = grid.horz
			|> update(grid.horz_shape(), { x: pos.x - 1, y: pos.y }, cell.left)
			|> update(grid.horz_shape(), { x: pos.x, y: pos.y }, cell.right)
		{ ..grid, vert, horz }
	}

	get : Grid, _ -> Cell
	get = |grid, pos| {
		up: get_at(grid.vert, grid.vert_shape(), { x: pos.x, y: pos.y - 1 }) ?? No,
		down: get_at(grid.vert, grid.vert_shape(), { x: pos.x, y: pos.y }) ?? No,
		left: get_at(grid.horz, grid.horz_shape(), { x: pos.x - 1, y: pos.y }) ?? No,
		right: get_at(grid.horz, grid.horz_shape(), { x: pos.x, y: pos.y }) ?? No,
	}

	to_str : Grid -> Str
	to_str = |grid| {
		var $bytes = []
		for y in 0..<grid.height {
			for x in 0..<grid.width {
				cell = grid.get({ x, y })
				$bytes = $bytes.append(cell_to_char.get(cell) ?? '.')
			}
			$bytes = $bytes.append('\n')
		}
		Str.from_utf8_lossy($bytes)
	}
}

compatible_with : Cell, Cell -> Bool
compatible_with = |cell1, cell2| {
	compatible = |c1, c2| match (c1, c2) {
		(Maybe, _) | (_, Maybe) => True
		(a, b) => a == b
	}
	compatible(cell1.left, cell2.left)
		and compatible(cell1.right, cell2.right)
		and compatible(cell1.up, cell2.up)
		and compatible(cell1.down, cell2.down)
}

input_cells : List((U8, Cell, I64))
input_cells = [
	('#', { up: No, down: No, left: No, right: No }, 0),
	('|', { up: Yes, down: Yes, left: No, right: No }, 2),
	('-', { up: No, down: No, left: Yes, right: Yes }, 3),
	('F', { up: No, down: Yes, left: No, right: Yes }, 5),
	('7', { up: No, down: Yes, left: Yes, right: No }, 7),
	('L', { up: Yes, down: No, left: No, right: Yes }, 11),
	('J', { up: Yes, down: No, left: Yes, right: No }, 13),
]

char_to_cell = input_cells.map(|(char, cell, _)| (char, cell)) |> Dict.from_list

cell_to_char = input_cells.map(|(char, cell, _)| (cell, char)) |> Dict.from_list

valid_cells = input_cells.drop_if(|(char, _, _)| char == '#').map(|(_, cell, _)| cell)

cell_to_cost = input_cells.map(|(_char, cell, cost)| (cell, cost)) |> Dict.from_list

solve : Grid -> Grid
solve = |grid| {
	var $grid = grid
	var $fixed_point = False
	while !$fixed_point {
		$fixed_point = True
		# TODO: Write an iterator probably
		for y in 0..<$grid.height {
			for x in 0..<$grid.width {
				cell = $grid.get({ x, y })
				if !valid_cells.contains(cell) {
					compatible_cells = valid_cells.keep_if(|c| c |> compatible_with(cell))
					match compatible_cells {
						[solution] => {
							$grid = $grid.set({ x, y }, solution)
							$fixed_point = False
						}
						_ => {}
					}
				}
			}
		}
	}
	$grid
}

cost : Grid -> I64
cost = |grid| {
	var $cost = 0
	for y in 0..<grid.height {
		for x in 0..<grid.width {
			cell = grid.get({ x, y })
			cost_factor = 1 + y + x * 1000
			$cost = $cost + cost_factor * (cell_to_cost.get(cell) ?? 0)
		}
	}
	$cost
}

part1 = |input| input |> Grid.parse |> solve |> cost

part2 = |input| {}

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	# Stdout.line!("Part 2: ${Str.inspect(part2(input))}")?
	Ok({})
}

example =
	\\...#..
	\\......
	\\F...F.
	\\L..7..
	\\......
	\\...#..
