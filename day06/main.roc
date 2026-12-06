app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

Graph : Dict(U64, List(U64))

parse : Str -> Graph
parse = |input| {
	parse_line = |line| {
		{ before, after } = line.split_first("-")?
		a = U64.from_str(before)?
		bs = after.split_on(",").map_try(U64.from_str)?
		Ok({ a, bs })
	}
	insert_link = |graph, a, b| graph
		.update(a, |l| List.append(l ?? [], b) |> Ok)
		.update(b, |l| List.append(l ?? [], a) |> Ok)

	input.split_on("\n")
		|> List.map(|line| parse_line(line) ?? crash "malformatted file: ${line}")
		|> List.fold(Dict.empty(), |graph, { a, bs }| bs.fold(graph, |g, b| insert_link(g, a, b)))
}

untangle : Graph -> List(U64)
untangle = |graph| {
	size = graph.len()
	side_len = size.to_f64().sqrt().floor_to_u64_try() ?? crash "perfect square"
	on_edge = |pos| pos.x == 0 or pos.x == side_len - 1 or pos.y == 0 or pos.y == side_len - 1

	# Now I need to breadth first search, figure out all the possible neighbors
	# we haven't seen. Give them possible locations, intersect all the possible locations
	bfs : List(U64), Dict(U64, { x : U64, y : U64 }) -> Dict(U64, { x : U64, y : U64 })
	bfs = |frontier, positions| {
		if (frontier.is_empty()) return positions
		new_frontier = frontier.fold(
			Dict.empty(),
			|dict, node| {
				pos = positions.get(node) ?? crash "valid node"
				neighbors = graph.get(node) ?? crash "valid node"
				neighbors
					.drop_if(|n| positions.contains(n))
					.fold(
						dict,
						|d, n| {
							var $possible = Set.empty()
							if pos.x + 1 < side_len {
								$possible = $possible.insert({ x: pos.x + 1, y: pos.y })
							}
							if pos.y + 1 < side_len {
								$possible = $possible.insert({ x: pos.x, y: pos.y + 1 })
							}
							d.update(
								n,
								|ps| match ps {
									Ok(cur) => Ok(Set.intersection(cur, $possible))
									Err(Missing) => Ok($possible)
								},
							)
						},
					)
			},
		)
		bfs(
			new_frontier.keys(),
			positions.insert_all(
				new_frontier.map(
					|_, possible_pos| match Set.to_list(possible_pos) {
						[pos] => pos
						multiple => multiple.find_first(on_edge) ?? crash "undetermined only on edges"
					},
				),
			),
		)
	}

	# Because the grid's orientation is naturally uncertain, we initially fix
	# it by choosing a random corner to put at (0,0) and randomly giving its
	# neighbors (0,1) and (1,0).
	positions = match graph.to_list().find_first(|(_, l)| l.len() == 2) {
		Ok((corner, [edge0, edge1])) => bfs(
			[edge0, edge1],
			Dict.from_list([
				(corner, { x: 0, y: 0 }),
				(edge0, { x: 1, y: 0 }),
				(edge1, { x: 0, y: 1 }),
			]),
		)
		_ => crash "should be unreachable"
	}
	dbg {
		side_len
	}
	Dict.fold(
		positions,
		List.repeat(0, size),
		|grid, n, pos| {
			idx = pos.x + pos.y * side_len
			grid.set(idx, n) ?? crash "valid index"
		},
	)
}

part1 = |input| {
	graph = parse(input)
	grid = untangle(graph)
	grid.get(grid.len() // 2) ?? crash "valid index"
}

part2 = |input| {
	graph = parse(input)
	grid = untangle(graph)
	# Rather than reorienting the whole grid, we just virtually flip it
	"fail"
}

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?
	Ok({})
}

expect part1(
	\\7-8
	\\6-9,8
	\\1-4,6
	\\5-7,6,2
	\\9-2,4
	\\3-1
	\\8-3
) == 6
