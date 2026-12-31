"""Makes the surface pictures of Bearville's buildings (ice, wood, snow) from
noise, so they tile and need no credits or downloads. Run it again after a change:
    python3 tools/village_textures.py
Writes assets/village/surfaces/*.png. Needs numpy and Pillow.
"""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512
OUT = Path(__file__).resolve().parent.parent / "assets/village/surfaces"
rng = np.random.default_rng(41)


def noise(cells_x: int, cells_y: int) -> np.ndarray:
    """Smooth tiling noise, 0..1, with this many cells across the picture."""
    grid = rng.random((cells_y, cells_x))
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    x, y = x * cells_x, y * cells_y
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    x1, y1 = (x0 + 1) % cells_x, (y0 + 1) % cells_y
    top = grid[y0, x0] * (1 - fx) + grid[y0, x1] * fx
    low = grid[y1, x0] * (1 - fx) + grid[y1, x1] * fx
    return top * (1 - fy) + low * fy


def clouds(first_x: int, first_y: int, octaves: int, keep: float = 0.5) -> np.ndarray:
    """Several sizes of noise on top of each other, stretched to 0..1."""
    total = np.zeros((SIZE, SIZE))
    for i in range(octaves):
        total += noise(first_x * 2**i, first_y * 2**i) * keep**i
    return stretch(total)


def stretch(a: np.ndarray) -> np.ndarray:
    return (a - a.min()) / (a.max() - a.min())


def bend(a: np.ndarray, by: float) -> np.ndarray:
    """Pushes the picture around with noise, so straight lines wander."""
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    dx, dy = (clouds(4, 4, 4) - 0.5) * by, (clouds(4, 4, 4) - 0.5) * by
    return a[(y + dy).astype(int) % SIZE, (x + dx).astype(int) % SIZE]


def cells(count: int) -> tuple[np.ndarray, np.ndarray]:
    """Distance to the nearest point, and how close the second one is (0 on the border)."""
    points = rng.random((count, 2)) * SIZE
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    near = np.full((SIZE, SIZE), 1e9)
    second = near.copy()
    for px, py in points:
        dx, dy = np.abs(x - px), np.abs(y - py)
        d = np.hypot(np.minimum(dx, SIZE - dx), np.minimum(dy, SIZE - dy))
        second = np.where(d < near, near, np.minimum(second, d))
        near = np.minimum(near, d)
    return near, second - near


def normals(height: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    return n / np.linalg.norm(n, axis=2, keepdims=True) * 0.5 + 0.5


def save(name: str, picture: np.ndarray) -> None:
    Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / name)


def soft_step(low: float, high: float, a: np.ndarray) -> np.ndarray:
    t = np.clip((a - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def ice() -> None:
    """Red: milky clouds. Green: cracks. Blue: frost and scratches on the
    surface. Alpha: air bubbles. And the melted, chipped surface as normals."""
    milky = soft_step(0.3, 0.8, clouds(3, 3, 6))
    big = 1 - soft_step(0.0, 5.0, bend(cells(9)[1], 90))
    small = 1 - soft_step(0.0, 2.6, bend(cells(34)[1], 60))
    # One side of a crack catches the light: it fades out slowly like a sheet.
    sheet = (1 - soft_step(0.0, 40.0, bend(cells(9)[1], 90))) * 0.35 * clouds(5, 5, 4)
    cracks = np.maximum(big * soft_step(0.35, 0.6, clouds(3, 3, 3)), small * 0.6 * soft_step(0.55, 0.75, clouds(4, 4, 3)))
    cracks = np.maximum(cracks, sheet)
    grain = clouds(24, 24, 4, 0.7)
    scratches = soft_step(0.72, 0.95, bend(clouds(3, 90, 2), 14))
    frost = np.clip(grain * 0.8 + scratches * 0.5, 0, 1)
    bubbles = np.zeros((SIZE, SIZE))
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    for px, py in rng.random((260, 2)) * SIZE:
        r = rng.uniform(1.2, 4.5) ** 1.1
        dx, dy = np.abs(x - px), np.abs(y - py)
        d = np.hypot(np.minimum(dx, SIZE - dx), np.minimum(dy, SIZE - dy) * 0.6)
        bubbles = np.maximum(bubbles, np.exp(-((d - r) ** 2) / 1.2) * 0.9 + (d < r) * 0.25)
    bubbles *= soft_step(0.4, 0.65, clouds(3, 3, 3))
    save("ice.png", np.dstack([milky, np.clip(cracks, 0, 1), frost, np.clip(bubbles, 0, 1)]))
    dents = cells(60)[0]
    height = clouds(4, 4, 5) * 9 + stretch(bend(dents, 20)) * 5 + grain * 0.5 - big * 1.2
    save("ice_normal.png", normals(height, 0.55))


def wood() -> None:
    """Weathered boards, grain running along the picture's height."""
    rings = bend(np.tile(np.linspace(0, 1, SIZE, endpoint=False), (SIZE, 1)), 46)
    lines = 0.5 + 0.5 * np.sin(rings * TAU * 11 + clouds(2, 1, 4) * 9)
    fibre = clouds(70, 3, 3, 0.7)
    split = soft_step(0.80, 0.93, bend(clouds(44, 2, 2), 8))
    tone = 0.40 * lines + 0.38 * fibre + 0.22 * clouds(4, 2, 4)
    dark, pale = np.array([0.17, 0.10, 0.055]), np.array([0.50, 0.34, 0.20])
    color = dark + (pale - dark) * tone[..., None]
    grey = color.mean(axis=2, keepdims=True) * np.array([1.0, 0.97, 0.92])
    color = color + (grey - color) * (soft_step(0.35, 0.8, clouds(3, 2, 4)) * 0.45)[..., None]
    color *= (1 - split * 0.75)[..., None]
    save("wood.png", color)
    save("wood_normal.png", normals(fibre * 1.6 + lines * 0.9 - split * 3.0, 0.8))


def snow() -> None:
    """Normals of settled snow. Blue channel swapped for sparkle, which the shader reads."""
    height = clouds(3, 3, 3) * 20 + clouds(30, 30, 4, 0.75) * 2.2
    picture = normals(height, 0.35)
    picture[..., 2] = (rng.random((SIZE, SIZE)) > 0.985) * rng.random((SIZE, SIZE))
    save("snow.png", picture)


TAU = 2 * np.pi
if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ice()
    wood()
    snow()
