app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

## Shape must be in row-major order
Shape := { width : I16, height : I16 }.{
	iter = |{ width, height, .. }| Iter.custom(
		{ x: 0.I16, y: 0.I16 },
		Ok((width.to_u64_try() ?? crash "invalid") * (height.to_u64_try() ?? crash "invalid")),
		|pos| {
			next = if (pos.x + 1 < width) { x: pos.x + 1, y: pos.y } else { x: 0, y: pos.y + 1 }
			if (pos.y >= height) Err(NoMore) else Ok((pos, next))
		},
	)

	idx_of = |{ width, height, .. }, { x, y }| {
		if (x < 0 or x >= width) return Err(OutOfBounds)
		if (y < 0 or y >= height) return Err(OutOfBounds)
		ux = x.to_u64_try() ?? crash "just checked"
		uy = y.to_u64_try() ?? crash "just checked"
		uwidth = width.to_u64_try() ?? crash "just checked"
		Ok(ux + uy * uwidth)
	}

}

get_at = |l, shape, pos| {
	idx = Shape.idx_of(shape, pos)?
	List.get(l, idx)
}

set_at = |l, shape, pos, v| {
	idx = Shape.idx_of(shape, pos)?
	List.set(l, idx, v)
}

known = 0xF0

up = { bit: 0b1000, shift: 3, direction: (0, -1) }

down = { bit: 0b0100, shift: 2, direction: (0, 1) }

left = { bit: 0b0010, shift: 1, direction: (-1, 0) }

right = { bit: 0b0001, shift: 0, direction: (1, 0) }

directions = [up, down, left, right]

# I could pack cell into a single byte, but AFAIK that won't improve anything
# because I only ever store Cell in a List w/ I16
Cell :: U8.{
	is_eq : _
	to_hash : _

	from_bits : List(U8) -> Cell
	from_bits = |bits| Cell.(bits.fold(0, U8.bitwise_or))

	to_str : Cell -> Str
	to_str = |cell| cell_to_char.get(cell).ok_or('.') |> List.single |> Str.from_utf8 ?? crash "invalid utf8"

	known_bits = |Cell.(cell)| U8.bitwise_and(cell, 0xF0).shr_wrap(4)
	connected_bits = |Cell.(cell)| U8.bitwise_and(cell, 0x0F)

	compatible_with : Cell, Cell -> Bool
	compatible_with = |cell1, cell2| {
		both_known = U8.bitwise_and(cell1.known_bits(), cell2.known_bits())
		differ = U8.bitwise_xor(cell1.connected_bits(), cell2.connected_bits())
		# They must not differ where they are both known
		U8.bitwise_and(both_known, differ) == 0
	}
}

input_cells = [
	{ char: '#', cell: Cell.from_bits([known]), cost: 0 },
	{ char: '|', cell: Cell.from_bits([known, up.bit, down.bit]), cost: 2 },
	{ char: '-', cell: Cell.from_bits([known, left.bit, right.bit]), cost: 3 },
	{ char: 'F', cell: Cell.from_bits([known, right.bit, down.bit]), cost: 5 },
	{ char: '7', cell: Cell.from_bits([known, left.bit, down.bit]), cost: 7 },
	{ char: 'L', cell: Cell.from_bits([known, up.bit, right.bit]), cost: 11 },
	{ char: 'J', cell: Cell.from_bits([known, up.bit, left.bit]), cost: 13 },
]

# TODO: Rework this to be a list
char_to_cell = input_cells.map(|{ char, cell, .. }| (char, cell)) |> Dict.from_list

cell_to_char = input_cells.map(|{ char, cell, .. }| (cell, char)) |> Dict.from_list

valid_cells = input_cells.drop_if(|{ char, .. }| char == '#').map(|{ cell, .. }| cell)

cell_to_cost = input_cells.map(|{ cell, cost, .. }| (cell, cost)) |> Dict.from_list

Edge : [Wall, Connection, Unknown]

Grid := {
	mode : [Part1, Part2],
	width : I16,
	height : I16,
	horz : List(Edge),
	vert : List(Edge),
	# strands[i] == i means the cell is not part of the strand
	# strands[i] == j means this strand has a cell at i and j
	# we don't need to update the middle because we don't use it
	strands : List(Pos),
}.{
	horz_shape = |grid| { width: grid.width - 1, height: grid.height }
	vert_shape = |grid| { width: grid.width, height: grid.height - 1 }

	parse : Str, _ -> Try(Grid, _)
	parse = |input, mode| {
		lines = input.trim().split_on("\n")
		width_u64 = lines.first().ok_or("").count_utf8_bytes()
		height_u64 = lines.len()

		width = width_u64.to_i16_try()?
		height = height_u64.to_i16_try()?
		horz = List.repeat(Unknown, (width_u64 - 1) * height_u64)
		vert = List.repeat(Unknown, width_u64 * (height_u64 - 1))
		# Every point maps to itself
		strands = Shape.iter({ width, height }) |> List.from_iter

		# input includes newlines
		input_shape = { width: width + 1, height }
		input_bytes = input.to_utf8()
		# XXX: Using lists is a hack around not having Iter.fold_try
		grid = Grid.({ mode, width, height, horz, vert, strands })
		Shape.iter(grid)
			|> List.from_iter
			|> List.fold_try(
				grid,
				|g, pos| {
					c = input_bytes |> get_at(input_shape, pos) ?? crash "must be in bounds"
					match char_to_cell.get(c) {
						Ok(cell) => g.set(pos, cell)
						Err(_) => Ok(g)
					}
				},
			)
	}

	# Helper which just handles strands
	link : Grid, Pos, Pos -> Try(Grid, _)
	link = |grid, a, b| {
		ea = grid.strands |> get_at(grid, a)?
		eb = grid.strands |> get_at(grid, b)?
		dbg ("link", { a, b, ea, eb })
		if (ea == b) return Err(MakesLoop)
		next = { ..grid, strands: grid.strands |> set_at(grid, ea, eb)? |> set_at(grid, eb, ea)? }
		match next.insert_at(ea, (eb.x - ea.x, eb.y - ea.x), Wall) {
			Ok(g) => Ok(g)
			Err(InvalidDirection) => Ok(next)
			Err(err) => Err(err)
		}
	}

	insert_at : Grid, Pos, (I16, I16), Edge -> Try(Grid, [OutOfBounds, InvalidDirection, ConflictingAssignment, MakesLoop])
	insert_at = |grid, pos, direction, kind| {
		dbg ("insert_at", { pos, direction, kind })

		# This is too clever for Part1 so it overly fills in the grid
		linked = if kind == Connection and grid.mode == Part2 {
			grid.link(pos, { x: pos.x + direction.0, y: pos.y + direction.1 })?
		} else {
			grid
		}

		update = |edges, shape, p, k| match get_at(edges, shape, p) ?? Wall {
			Unknown => set_at(edges, shape, p, k)
			already_set if already_set == k => Ok(edges)
			_ => Err(ConflictingAssignment)
		}
		match direction {
			(0, -1) => Ok({ ..linked, vert: update(grid.vert, grid.vert_shape(), { x: pos.x, y: pos.y - 1 }, kind)? })
			(0, 1) => Ok({ ..linked, vert: update(grid.vert, grid.vert_shape(), { x: pos.x, y: pos.y }, kind)? })
			(-1, 0) => Ok({ ..linked, horz: update(grid.horz, grid.horz_shape(), { x: pos.x - 1, y: pos.y }, kind)? })
			(1, 0) => Ok({ ..linked, horz: update(grid.horz, grid.horz_shape(), { x: pos.x, y: pos.y }, kind)? })
			_ => Err(InvalidDirection)
		}
	}

	set : Grid, Pos, Cell -> Try(Grid, _)
	set = |grid, pos, cell| directions.fold_try(
		grid,
		|g, dir| {
			kind = if U8.bitwise_and(cell.connected_bits(), dir.bit) == dir.bit {
				Connection
			} else {
				Wall
			}
			g.insert_at(pos, dir.direction, kind)
		},
	)

	get : Grid, Pos -> Cell
	get = |grid, pos| {
		bit_for : Edge -> U8
		bit_for = |edge| match edge {
			Wall => 0b1_0000
			Connection => 0b1_0001
			Unknown => 0b0_0000
		}
		Cell.from_bits([
			# XXX: I have to repeat this code a lot. I wonder if I can fix that
			get_at(grid.vert, grid.vert_shape(), { x: pos.x, y: pos.y - 1 }).ok_or(Wall)
				|> bit_for
				|> U8.shl_wrap(up.shift),
			get_at(grid.vert, grid.vert_shape(), { x: pos.x, y: pos.y }).ok_or(Wall)
				|> bit_for
				|> U8.shl_wrap(down.shift),
			get_at(grid.horz, grid.horz_shape(), { x: pos.x - 1, y: pos.y }).ok_or(Wall)
				|> bit_for
				|> U8.shl_wrap(left.shift),
			get_at(grid.horz, grid.horz_shape(), { x: pos.x, y: pos.y }).ok_or(Wall)
				|> bit_for
				|> U8.shl_wrap(right.shift),
		])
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

solve : Grid -> Try(Grid, _)
solve = |grid| {
	var $grid = grid
	var $fixed_point = False
	while !$fixed_point {
		$fixed_point = True
		for pos in Shape.iter(grid) {
			cell = $grid.get(pos)
			if !valid_cells.contains(cell) {
				compatible_cells = valid_cells.keep_if(|c| cell.compatible_with(c))
				match compatible_cells {
					[solution] => {
						$grid = $grid.set(pos, solution)?
						$fixed_point = False
					}
					_ => {}
				}
			}
		}
	}
	Ok($grid)
}

cost : Grid -> U64
cost = |grid| Shape.iter(grid)
	.map(
		|pos| {
			cell = grid.get(pos)
			x = pos.x.to_u64_try() ?? crash "must be positive"
			y = pos.y.to_u64_try() ?? crash "must be positive"
			cost_factor = 1 + y + x * 1000
			cost_factor * cell_to_cost.get(cell).ok_or(0)
		},
	)
	.sum()

part1 = |input| {
	grid = Grid.parse(input, Part1)?
	solved = solve(grid)?
	Ok(cost(solved))
}

Pos : { x : I16, y : I16 }

# bfs : U64, List({ grid : Grid, pos : Pos, seen : Set(Pos) }) -> Try(Grid, [NoSolution])
# bfs = |target, queue| match queue.first() {
# 	Err(_) => Err(NoSolution)
# 	Ok({ grid, pos, seen }) => if seen.len() == target - 1 {
# 		Ok(grid)
# 	} else {
# 		dbg grid.to_str()
# 		cell = grid.get(pos)
# 		children = valid_cells
# 			.keep_if(|c| cell.compatible_with(c) |> compatible_with(cell))
# 			.join_map(
# 				|(c, offsets)| offsets.map(
# 					|(dx, dy)| {
# 						grid: grid.set(pos, c),
# 						pos: { x: pos.x + dx, y: pos.y + dy },
# 						seen: seen.insert(pos),
# 					},
# 				),
# 			)
# 			.drop_if(|child| seen.contains(child.pos))
# 		bfs(target, queue.drop_at(0).concat(children))
# 	}
# }

# part2 = |input| {
# 	grid = Grid.parse(input)
# 	cant_hit = input.to_utf8().keep_if(|c| c == '#').len()
# 	target = I16.to_u64_wrap(grid.width * grid.height) - cant_hit
# 	solution = bfs(target, [{ grid, pos: { x: 0, y: 0 }, seen: Set.empty() }]) ?? crash "no solution"
# 	# cost(solution)
# 	solution
# }

main! = |_args| {
	# path = Path.from_os_str(args.first()?)
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	# grid = part2(input)
	# Stdout.write!("\nPart 2 Grid:\n${grid.to_str()}")?
	# Stdout.line!("Part 2: ${Str.inspect(cost(grid))}")?
	Ok({})
}

example =
	\\...#..
	\\......
	\\F...F.
	\\L..7..
	\\......
	\\...#..

expect {
	answer = part1(example)
	dbg answer
	answer == Ok(290521)
}
