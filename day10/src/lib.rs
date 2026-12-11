// "Maybe tomorrow."
use pathfinding::prelude::{Matrix, astar, bfs, dijkstra_all, kuhn_munkres_min};

type Pos = (usize, usize);

fn regions(input: &str) -> Vec<Matrix<u8>> {
    input
        .replace('\r', "")
        .split("\n\n")
        .filter(|r| !r.trim().is_empty())
        .map(|r| {
            Matrix::from_rows(r.trim().lines().map(str::bytes))
                .expect("regions must be rectangular")
        })
        .collect()
}

fn find(m: &Matrix<u8>, tile: u8) -> Vec<Pos> {
    m.keys().filter(|&p| m[p] == tile).collect()
}

fn open_neighbours(m: &Matrix<u8>, p: Pos) -> impl Iterator<Item = Pos> + '_ {
    m.neighbours(p, false).filter(|&n| m[n] != b'#')
}

#[must_use]
pub fn part1(input: &str) -> u64 {
    regions(input)
        .iter()
        .map(|m| {
            let (robots, shelters) = (find(m, b'@'), find(m, b'S'));
            let cost = Matrix::from_fn(robots.len(), shelters.len(), |(r, s)| {
                bfs(
                    &robots[r],
                    |&p| open_neighbours(m, p),
                    |&p| p == shelters[s],
                )
                .map_or(i64::from(u32::MAX), |path| path.len() as i64 - 1)
            });
            kuhn_munkres_min(&cost).0 as u64
        })
        .product()
}

#[must_use]
pub fn part2(input: &str) -> u64 {
    regions(input)
        .iter()
        .map(|m| {
            let mut to_shelter = Matrix::new(m.rows, m.columns, usize::MAX);
            for s in find(m, b'S') {
                to_shelter[s] = 0;
                for (p, (_, d)) in dijkstra_all(&s, |&p| open_neighbours(m, p).map(|n| (n, 1))) {
                    to_shelter[p] = to_shelter[p].min(d);
                }
            }
            let step = |robots: &Vec<Pos>, dir| -> Vec<Pos> {
                let moved = |p| m.move_in_direction(p, dir).filter(|&n| m[n] != b'#');
                robots.iter().map(|&p| moved(p).unwrap_or(p)).collect()
            };
            let (_, steps) = astar(
                &find(m, b'@'),
                |robots| [(-1, 0), (1, 0), (0, -1), (0, 1)].map(|dir| (step(robots, dir), 1)),
                |robots| robots.iter().map(|&p| to_shelter[p]).max().unwrap_or(0),
                |robots| robots.iter().all(|&p| m[p] == b'S'),
            )
            .expect("robots can never all be in shelters at once");
            steps as u64
        })
        .product()
}
