--!strict
-- ReplicatedStorage/Configs/VitalsConfig.luau
-- KEBUTUHAN TUBUH: makan, minum, energi, dan kesehatan. Hitungannya murni angka (mudah diuji); EnergyService di server
-- yang menjalankannya, layar pemain hanya membaca hasilnya.

local VitalsConfig = {}

export type Vitals = { Hunger: number, Thirst: number, Health: number, Energy: number }

VitalsConfig.TICK_SECONDS = 5
VitalsConfig.HUNGER_PER_TICK = 0.30 -- habis dalam kira-kira 28 menit
VitalsConfig.THIRST_PER_TICK = 0.42 -- habis dalam kira-kira 20 menit
VitalsConfig.SPRINT_FACTOR = 1.6 -- berlari membuat lebih cepat lapar & haus
VitalsConfig.SPRINT_ENERGY = 1.6 -- energi yang terpakai per putaran saat berlari
VitalsConfig.ENERGY_REGEN = 1 -- pulih pelan bila tidak lapar, tidak haus, dan tidak berlari
VitalsConfig.LOW = 25
VitalsConfig.FAINT = { Health = 60, Hunger = 50, Thirst = 50, Energy = 50 } -- keadaan setelah pingsan
VitalsConfig.WELL_DRINK = 45

-- Satu putaran (5 detik). `running` = pemain sedang berlari.
function VitalsConfig.Step(v: Vitals, running: boolean): Vitals
	local pace = if running then VitalsConfig.SPRINT_FACTOR else 1
	local hunger = math.max(0, v.Hunger - VitalsConfig.HUNGER_PER_TICK * pace)
	local thirst = math.max(0, v.Thirst - VitalsConfig.THIRST_PER_TICK * pace)
	local fed = hunger > 35 and thirst > 35
	local energy = v.Energy
	if running then
		energy -= VitalsConfig.SPRINT_ENERGY
	elseif fed then
		energy += VitalsConfig.ENERGY_REGEN
	end
	local health = v.Health
	if hunger <= 0 then
		health -= 1.5
	end
	if thirst <= 0 then
		health -= 2
	end
	if fed then
		health += 1.5
	end
	return { Hunger = hunger, Thirst = thirst, Health = math.clamp(health, 0, 100), Energy = math.clamp(energy, 0, 100) }
end

return VitalsConfig
