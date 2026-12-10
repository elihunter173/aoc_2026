app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

Pos : { x : I16, y : I16 }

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

Offset : (I16, I16)

Direction : { bit : U8, shift : U8, offset : Offset, edge_offset : Offset }

up = { bit: 0b1000, shift: 3, offset: (0, -1), edge_offset: (0, -1) }

down = { bit: 0b0100, shift: 2, offset: (0, 1), edge_offset: (0, 1) }

left = { bit: 0b0010, shift: 1, offset: (-1, 0), edge_offset: (-1, 0) }

right = { bit: 0b0001, shift: 0, offset: (1, 0), edge_offset: (0, 0) }

directions = [up, down, left, right]

# I could pack cell into a single byte, but AFAIK that won't improve anything
# because I only ever store Cell in a List w/ I16
Cell :: U8.{
	is_eq : _
	to_hash : _

	from_bits : List(U8) -> Cell
	from_bits = |bits| Cell.(bits.fold(0, U8.bitwise_or))

	to_str : Cell -> Str
	to_str = |cell| {
		var $bytes = []
		$bytes = $bytes.append(cell_to_char.get(cell).ok_or('.'))
		$bytes = $bytes.append(' ')
		Cell.(bits) = cell
		for i in (0..<8).iter_rev() {
			c = if (U8.bitwise_and(bits, U8.shl_wrap(1, i)) != 0) '1' else '0'
			$bytes = $bytes.append(c)
		}
		Str.from_utf8($bytes) ?? crash "invalid utf8"
	}

	known_bits = |Cell.(bits)| U8.bitwise_and(bits, 0xF0).shr_wrap(4)
	connected_bits = |Cell.(bits)| U8.bitwise_and(bits, 0x0F)

	connected_to = |cell, dir| U8.bitwise_and(cell.connected_bits(), dir.bit) == dir.bit
	degree = |cell| U8.count_one_bits(cell.connected_bits())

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
	width : I16,
	height : I16,
	edges : List(Edge),
	# strands[i] == i means the cell is not part of the strand
	# strands[i] == j means this strand has a cell at i and j
	# we don't need to update the middle because we don't use it
	# Strands needs to count the length of the strand
	strands : List({ end : Pos, len : U64 }),
}.{
	edges_shape = |grid| { width: grid.width, height: grid.height * 2 }

	parse : Str -> Try((Grid, U64), _)
	parse = |input| {
		lines = input.trim().split_on("\n")
		width_u64 = lines.first().ok_or("").count_utf8_bytes()
		height_u64 = lines.len()

		width = width_u64.to_i16_try()?
		height = height_u64.to_i16_try()?
		edges = List.repeat(Unknown, width_u64 * 2 * height_u64)
		# Every point maps to itself
		strands = Shape.iter({ width, height }).map(|end| { end, len: 1 }) |> List.from_iter

		# input includes newlines
		input_shape = { width: width + 1, height }
		input_bytes = input.to_utf8()
		var $unreachable = 0
		var $grid = Grid.({ width, height, edges, strands })
		for pos in Shape.iter($grid) {
			c = input_bytes |> get_at(input_shape, pos) ?? crash "must be in bounds"
			if c == '#' {
				$unreachable = $unreachable + 1
			}
			match char_to_cell.get(c) {
				Ok(cell) => match $grid.set(pos, cell) {
					Ok((g, loop)) => {
						$grid = g
						$unreachable = $unreachable + match loop {
							Loop(n) => n
							NoLoop => 0
						}
					}
					Err(_) => {}
				}
				Err(_) => {}
			}
		}
		Ok(($grid, $unreachable))
	}

	edge_pos : Pos, Direction -> Pos
	edge_pos = |pos, dir| { x: pos.x + dir.edge_offset.0, y: 2 * pos.y + dir.edge_offset.1 }

	insert_at : Grid, Pos, Direction, Edge -> Try((Grid, [NoLoop, Loop(U64)]), [OutOfBounds, InvalidDirection, ConflictingAssignment])
	insert_at = |grid, pos, dir, want| {
		join = |strands, shape, a, b| {
			{ end: ea, len: len1 } = strands |> get_at(shape, a)?
			{ end: eb, len: len2 } = strands |> get_at(shape, b)?
			len = len1 + len2
			next = strands |> set_at(shape, ea, { end: eb, len })? |> set_at(shape, eb, { end: ea, len })?
			loop = if ea == b {
				# dbg ("loop", len, { a, b, ea, eb, strands })
				Loop(len1)
			} else NoLoop
			Ok((next, loop))
		}

		edge_p = Grid.edge_pos(pos, dir)
		curr = get_at(grid.edges, grid.edges_shape(), edge_p) ?? Wall
		match (curr, want) {
			(Unknown, Connection) => {
				edges = set_at(grid.edges, grid.edges_shape(), edge_p, want)?
				(strands, loop) = join(grid.strands, grid, pos, { x: pos.x + dir.offset.0, y: pos.y + dir.offset.1 })?
				Ok(({ ..grid, edges, strands }, loop))
			}
			(Unknown, Wall) => {
				edges = set_at(grid.edges, grid.edges_shape(), edge_p, want)?
				Ok(({ ..grid, edges }, NoLoop))
			}
			(c, w) if c == w => Ok((grid, NoLoop))
			_ => {
				# dbg ("update", pos, dir, want, grid.to_str())
				Err(ConflictingAssignment)
			}
		}
	}

	set : Grid, Pos, Cell -> Try((Grid, [NoLoop, Loop(U64)]), _)
	set = |grid, pos, cell| directions.fold_try(
		(grid, NoLoop),
		|(g, l), dir| {
			result = g.insert_at(
				pos,
				dir,
				if cell.connected_to(dir) {
					Connection
				} else {
					Wall
				},
			)
			match result {
				Ok((g_next, l_next)) => {
					combined = match (l, l_next) {
						(Loop(n), Loop(m)) => Loop(n + m)
						(Loop(n), NoLoop) | (NoLoop, Loop(n)) => Loop(n)
						(NoLoop, NoLoop) => NoLoop
					}
					Ok((g_next, combined))
				}
				Err(err) => Err(err)
			}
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
		Cell.from_bits(
			directions.map(
				|dir|
					get_at(grid.edges, grid.edges_shape(), Grid.edge_pos(pos, dir)).ok_or(Wall)
						|> bit_for
						|> U8.shl_wrap(dir.shift),
			),
		)
	}

	to_str : Grid -> Str
	to_str = |grid| {
		var $bytes = []
		for y in 0..<grid.height {
			$bytes = $bytes.append('\n')
			for x in 0..<grid.width {
				cell = grid.get({ x, y })
				$bytes = $bytes.append(cell_to_char.get(cell) ?? '.')
			}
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
						($grid, _) = $grid.set(pos, solution)?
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
	(grid, _) = Grid.parse(input)?
	solved = solve(grid)?
	Ok(cost(solved))
}

dfs : Grid, U64, Pos, _ -> Try(Grid, _)
dfs = |grid, target, pos, from_direction| {
	# dbg ("dfs", pos, from_direction, grid.to_str())
	cell = grid.get(pos)
	for c in valid_cells.keep_if(|c| cell.compatible_with(c)) {
		for dir in directions.keep_if(|dir| c.connected_to(dir) and dir.offset != from_direction) {
			# dbg ("checking", pos, cell.to_str(), "with", c.to_str(), "in", dir.offset)
			# I think I need to jump to the end of the strand
			next = { x: pos.x + dir.offset.0, y: pos.y + dir.offset.1 }
			reversed_offset = (dir.offset.0 * -1, dir.offset.1 * -1)
			# XXX: This copies every iteration. I need to get rid of that copy to run faster...
			rtn = grid.set(pos, c)
			# dbg rtn.map_ok(|(_g, loop)| loop)
			match rtn {
				# XXX: I'm not counting the loop right
				Ok((g, Loop(n))) if n >= target => return Ok(g)
				Ok((g, NoLoop)) => match dfs(g, target, next, reversed_offset) {
					Ok(x) => return Ok(x)
					_ => {}
				}
				_ => {}
			}
		}
	}
	Err(NoSolution)
}

part2 = |input| {
	(grid, unreachable) = Grid.parse(input)?
	# dbg grid
	target = grid.width.to_u64_wrap() * grid.height.to_u64_wrap() - unreachable
	solution = dfs(grid, target, { x: 0, y: 0 }, (0, 0)) ?? crash "no solution"
	Ok(solution)
	# Ok(cost(solution))
}

main! = |args| {
	path = Path.from_os_str(args.first()?)
	input = Path.read_utf8!(path)?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	grid = part2(input)?
	Stdout.line!("\nPart 2 Grid:${grid.to_str()}")?
	Stdout.line!("Part 2: ${Str.inspect(cost(grid))}")?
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
	for c in valid_cells {
		dbg c.to_str()
	}
	match part2(example) {
		Ok(answer) => {
			dbg "yesss"
			dbg answer.to_str()
			dbg cost(answer)
		}
		Err(err) => {
			dbg err
		}
	}
	False
}
