app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

Graph : Dict(I64, List(I64))

parse : Str -> Graph
parse = |input| {
	parse_line = |line| {
		{ before, after } = line.split_first("-")?
		a = I64.from_str(before)?
		bs = after.split_on(",").map_try(I64.from_str)?
		Ok({ a, bs })
	}
	insert_link = |graph, a, b| graph
		.update(a, |l| List.append(l ?? [], b) |> Ok)
		.update(b, |l| List.append(l ?? [], a) |> Ok)

	input.split_on("\n")
		|> List.map(|line| parse_line(line) ?? crash "malformatted file: ${line}")
		|> List.fold(Dict.empty(), |graph, { a, bs }| bs.fold(graph, |g, b| insert_link(g, a, b)))
}

side_length = |graph| graph.len().to_f64().sqrt().floor_to_i64_try() ?? crash "perfect square"

Search(state, v) : state, (I64, { x : I64, y : I64 }) -> [Continue(state), Found(v)]

search_graph : Graph, state, Search(state, v) -> v
search_graph = |graph, state, search| {
	side_len = side_length(graph)
	on_edge = |pos| pos.x == 0 or pos.x == side_len - 1 or pos.y == 0 or pos.y == side_len - 1

	(corner, edge0, edge1) = match graph.to_list().find_first(|(_, l)| l.len() == 2) {
		Ok((c, [e0, e1])) => (c, e0, e1)
		_ => crash "should be unreachable"
	}
	var $frontier = [edge0, edge1]
	var $positions = Dict.from_list([
		(corner, { x: 0, y: 0 }),
		(edge0, { x: 1, y: 0 }),
		(edge1, { x: 0, y: 1 }),
	])
	var $searcher_state = state

	while !$frontier.is_empty() {
		new_frontier = $frontier.fold(
			Dict.empty(),
			|dict, node| {
				pos = $positions.get(node) ?? crash "valid node"
				neighbors = graph.get(node) ?? crash "valid node"
				neighbors
					.drop_if(|n| $positions.contains(n))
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

		$frontier = new_frontier.keys()
		for (n, possible_pos) in new_frontier {
			pos = match Set.to_list(possible_pos) {
				[p] => p
				multiple => multiple.find_first(on_edge) ?? crash "undetermined only on edges"
			}
			$searcher_state = match search($searcher_state, (n, pos)) {
				Continue(st) => st
				Found(v) => return v
			}
			$positions = $positions.insert(n, pos)
		}
	}
	crash "not found"
}

part1 = |input| {
	graph = parse(input)
	side_len = side_length(graph)
	middle = { x: side_len / 2, y: side_len / 2 }
	search_graph(graph, {}, |{}, (n, pos)| if (pos == middle) Found(n) else Continue({}))
}

orient = |points| {
	# I can't figure out if there's a smarter way to do this so fuck it we're just
	# going to try every orientation
	# |a, b|
	# |c, d|
	orientation_matrices = [
		# rotations
		{ a: 1, b: 0, c: 0, d: 1 },
		{ a: 0, b: -1, c: 1, d: 0 },
		{ a: -1, b: 0, c: 0, d: -1 },
		{ a: 0, b: 1, c: -1, d: 0 },
		# flips
		{ a: -1, b: 0, c: 0, d: 1 },
		{ a: 1, b: 0, c: 0, d: -1 },
		{ a: 0, b: 1, c: 1, d: 0 },
		{ a: 0, b: -1, c: -1, d: 0 },
	]

	known = { l1: { x: 47, y: 30 }, l2: { x: 29, y: 59 }, l3: { x: 56, y: 35 } }
	offset_of = |a, b| { x: a.x - b.x, y: a.y - b.y }
	for matrix in orientation_matrices {
		l1_offset = offset_of(known.l1, matmul(matrix, points.l1))
		l2_offset = offset_of(known.l2, matmul(matrix, points.l2))
		l3_offset = offset_of(known.l3, matmul(matrix, points.l3))
		if l1_offset == l2_offset and l2_offset == l3_offset {
			return { matrix, offset: l1_offset }
		}
	}
	crash "one orientation must work"
}

matmul = |{ a, b, c, d }, { x, y }| { x: a * x + b * y, y: c * x + d * y }

part2 = |input| {
	graph = parse(input)
	found_points = search_graph(
		graph,
		{ l1: Unknown, l2: Unknown, l3: Unknown, l2026: Unknown },
		|points, (n, pos)| {
			next = match n {
				1 => { ..points, l1: Known(pos) }
				2 => { ..points, l2: Known(pos) }
				3 => { ..points, l3: Known(pos) }
				2026 => { ..points, l2026: Known(pos) }
				_ => points
			}
			match next {
				{ l1: Known(l1), l2: Known(l2), l3: Known(l3), l2026: Known(l2026) } => Found({ l1, l2, l3, l2026 })
				_ => Continue(next)
			}
		},
	)
	{ matrix, offset } = orient(found_points)
	rotated = matmul(matrix, found_points.l2026)
	{ x: rotated.x + offset.x, y: rotated.y + offset.y }
}

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	Stdout.line!("Part 2: ${Str.inspect(part2(input))}")?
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
