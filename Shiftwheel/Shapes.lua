-- Written by tools/bake_lights.py: middle x, middle y, width and height of
-- every texture of the ring, in ring radii.
local _, ns = ...

ns.SHAPES = {
	left_thin = { -0.9008, 0, 0.2283, 1.2217 },
	left_normal = { -0.9019, 0, 0.2472, 1.2343 },
	left_bold = { -0.9034, 0, 0.2751, 1.253 },
	left_glow = { -0.9013, 0, 0.6373, 1.6277 },
	right_thin = { 0.9008, 0, 0.2283, 1.2217 },
	right_normal = { 0.9019, 0, 0.2472, 1.2343 },
	right_bold = { 0.9034, 0, 0.2751, 1.253 },
	right_glow = { 0.9013, 0, 0.6373, 1.6277 },
	top_thin = { 0, 0.9008, 1.2217, 0.2283 },
	top_normal = { 0, 0.9019, 1.2343, 0.2472 },
	top_bold = { 0, 0.9034, 1.253, 0.2751 },
	top_glow = { 0, 0.9013, 1.6277, 0.6373 },
	right1_thin = { 0.9003, -0.3269, 0.2274, 0.5679 },
	right1_normal = { 0.9014, -0.3298, 0.2463, 0.5747 },
	right1_bold = { 0.903, -0.3342, 0.2741, 0.5847 },
	right1_glow = { 0.9008, -0.3283, 0.6364, 0.9711 },
	right2_thin = { 0.9003, 0.3269, 0.2274, 0.5679 },
	right2_normal = { 0.9014, 0.3298, 0.2463, 0.5747 },
	right2_bold = { 0.903, 0.3342, 0.2741, 0.5847 },
	right2_glow = { 0.9008, 0.3283, 0.6364, 0.9711 },
	top1_thin = { -0.3269, 0.9003, 0.5679, 0.2274 },
	top1_normal = { -0.3298, 0.9014, 0.5747, 0.2463 },
	top1_bold = { -0.3342, 0.903, 0.5847, 0.2741 },
	top1_glow = { -0.3283, 0.9008, 0.9711, 0.6364 },
	top2_thin = { 0.3269, 0.9003, 0.5679, 0.2274 },
	top2_normal = { 0.3298, 0.9014, 0.5747, 0.2463 },
	top2_bold = { 0.3342, 0.903, 0.5847, 0.2741 },
	top2_glow = { 0.3283, 0.9008, 0.9711, 0.6364 },
	slice_thin = { 0, 1, 0.12, 0.12 },
	slice_normal = { 0, 1, 0.12, 0.12 },
	slice_bold = { 0, 1, 0.12, 0.12 },
	slice_half_thin = { 0, 1, 0.12, 0.12 },
	slice_half_normal = { 0, 1, 0.12, 0.12 },
	slice_half_bold = { 0, 1, 0.12, 0.12 },
	slice_glow = { 0, 1, 0.52, 0.52 },
	link = { 0, 0, 2.4, 2.4 },
}

-- Where each arc starts and ends when it fills, in degrees, and its slices.
ns.ARCS = {
	left = { 217, 143, 24 },
	right = { -37, 37, 24 },
	top = { 127, 53, 24 },
	right1 = { -37, -2.5, 12 },
	right2 = { 2.5, 37, 12 },
	top1 = { 127, 92.5, 12 },
	top2 = { 87.5, 53, 12 },
}
