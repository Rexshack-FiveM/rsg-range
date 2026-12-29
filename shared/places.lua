-- The two shooting ranges the game has. All numbers are from its own scripts range_modern.c and range_modern_mp.c.
-- door: the door to the hall, where people start. stations: where the two shooters stand, left and right. turn: direction of the targets.
-- near and far: three corners of the area under the ceiling where targets hang: front left, back left, front right.
Places = {
    { id = 'pillbox', name = 'Ammu-Nation, Pillbox Hill', door = vector3(6.8179, -1098.2095, 29.9469), heading = 345.171, turn = 160.0,
        stations = { vector3(12.2249, -1096.9102, 28.8347), vector3(14.2448, -1097.8670, 28.8348) },
        near = { vector3(12.617, -1092.35, 31.58), vector3(16.475, -1081.5134, 31.58), vector3(17.325, -1094.09, 31.58) },
        far = { vector3(16.995, -1080.04, 31.58), vector3(19.475, -1073.203, 31.58), vector3(21.945, -1081.93, 31.58) } },
    { id = 'cypress', name = 'Ammu-Nation, Cypress Flats', door = vector3(827.5342, -2160.4927, 29.7688), heading = 177.8, turn = 359.0,
        stations = { vector3(822.7182, -2163.6190, 28.6567), vector3(820.8112, -2163.2612, 28.6568) },
        near = { vector3(824.1354, -2167.8152, 31.4334), vector3(824.0692, -2179.004, 31.3222), vector3(819.0558, -2167.5212, 31.4334) },
        far = { vector3(823.9216, -2180.9316, 31.2504), vector3(823.936, -2188.2485, 31.1813), vector3(818.8218, -2180.8616, 31.3736) } },
}

-- A place for a target: row 1 (front) to 4, column 1 (left) to 5, as the game divides the area.
local ROW, COLUMN = { 0.2, 0.4, 0.6, 0.8 }, { 0.05, 0.275, 0.5, 0.725, 0.95 }
function SlotAt(place, far, row, column)
    local a = Places[place][far and 'far' or 'near']
    return a[1] + (a[2] - a[1]) * ROW[row] + (a[3] - a[1]) * COLUMN[column]
end
Rings = { { 0.075, 100 }, { 0.145, 50 }, { 0.215, 25 }, { 0.285, 10 } } -- metres from the middle, and points
