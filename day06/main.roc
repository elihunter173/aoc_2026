app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

## Graph is an undirected graph of U64 nodes in the range 1..=max_num with a
## max degree of `Graph.max_degree`.
Graph := { adjacencies : List(U64), degrees : List(U8) }.{
	max_degree = 4

	create : U64 -> Graph
	create = |max_num| {
		adjacencies: List.repeat(0, max_num * Graph.max_degree),
		degrees: List.repeat(0, max_num),
	}

	insert_link : Graph, U64, U64 -> Try(Graph, [InvalidNode])
	insert_link = |graph, a, b| {
		[(a, b), (b, a)].fold_try(
			graph,
			|g, link| {
				idx = link.0 - 1
				degree = g.degrees.get(idx)?
				Ok({
					adjacencies: g.adjacencies.set(idx * Graph.max_degree + degree.to_u64(), link.1)?,
					degrees: g.degrees.set(idx, degree + 1)?,
				})
			},
		).map_err(|OutOfBounds| InvalidNode)
	}

	neighbors : Graph, U64 -> Try(List(U64), [InvalidNode])
	neighbors = |graph, a| {
		degree = graph.degrees.get(a - 1) ? |_| InvalidNode
		Ok(graph.adjacencies.sublist({ start: (a - 1) * Graph.max_degree, len: degree.to_u64() }))
	}
}

parse : Str -> Try(Graph, _)
parse = |input| {
	# I wish that Str.split_if existed 😔
	max_num = input
		.to_utf8()
		.split_if(|c| c < '0' or c > '9')
		.map_try(|digits| digits.map(|d| d - '0') |> U64.from_int_digits)?
		.max()?

	parsed_lines = input.split_on("\n").map_try(
		|line| {
			{ before, after } = line.split_first("-")?
			a = U64.from_str(before)?
			bs = after.split_on(",").map_try(U64.from_str)?
			Ok({ a, bs })
		},
	)?

	parsed_lines.fold_try(
		Graph.create(max_num),
		|graph, { a, bs }| bs.fold_try(graph, |g, b| g.insert_link(a, b)),
	)
}

untangle : Graph -> Try(List(U64), _)
untangle = |graph| {
	# Because the grid's orientation is naturally uncertain, we initially fix
	# it by choosing a random corner to put at (0,0) and randomly giving its
	# neighbors (0,1) and (1,0).
	corner = 1 + (graph.degrees.find_first_index(|d| d == 2) ?? crash "no corners")
	edges = match graph.neighbors(corner) {
		Ok([edge0, edge1]) => (edge0, edge1)
		a => {
			dbg a
			crash "unreachable"
		}
	}

	starting_positions = Dict.from_list([
		(corner, { x: 0, y: 0 }),
		(edges.0, { x: 1, y: 0 }),
		(edges.1, { x: 0, y: 1 }),
	])

	size = graph.degrees.len()
	side_len = size.to_f64().sqrt().floor_to_u64_try() ?? crash "perfect square"
	dbg { size, side_len }

	# Now I need to breadth first search, figure out all the possible neighbors
	# we haven't seen. Give them possible locations, intersect all the possible locations
	bfs : List(U64), Dict(U64, { x : U64, y : U64 }) -> Dict(U64, { x : U64, y : U64 })
	bfs = |frontier, positions| {
		if (frontier.is_empty()) return positions
		# For every element in the frontier, find its neighbors + a set of
		# their possible positions. Then intersect the possible positions with
		# what is already there. Afterwards, every set should be a single element
		new_frontier = frontier.fold_try(
			Dict.empty(),
			|dict, node| {
				pos = positions.get(node)?
				graph.neighbors(node)?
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
					|> Ok
			},
		) ?? crash "no errors"
		dbg { frontier, positions }
		bfs(
			new_frontier.keys(),
			positions.insert_all(
				new_frontier.map(
					|k, possible_pos| match Set.to_list(possible_pos) {
						[pos] => pos
						# Around the edges, we cannot fully determine everything.
						# If we were smart, I would make sure that only a single
						# node claimed a position, but I can't think of how to do
						# that. So I'm doing this for now.
						multiple => multiple.find_first(|pos| pos.x == 0 or pos.x == side_len - 1 or pos.y == 0 or pos.y == side_len - 1) ?? crash "must be edge: ${Str.inspect({ k, multiple })}"
					},
				),
			),
		)
	}
	dbg corner
	bfs([edges.0, edges.1], starting_positions)
		|> Dict.fold(
			List.repeat(0, size),
			|grid, n, pos| {
				idx = pos.x + pos.y * side_len
				grid.set(idx, n) ?? crash "valid index"
			},
		)
		|> Ok
}

part1 = |input| {
	graph = parse(input) ?? crash "parse"
	grid = untangle(graph) ?? crash "untangle"
	dbg grid
	grid.get(grid.len() // 2) ?? crash "get"
}

# part2 = |input| solve(input, 1_000_000)

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	# Stdout.line!("Part 2: ${part2(input).to_str()}")?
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
