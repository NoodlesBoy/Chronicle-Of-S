extends RefCounted
## Existing-room effect coordinates only. This data does not generate map art or geometry.
const ROOMS := {
	"Hanoi_R01": [
		{"name":"WestAirlock","origin":Vector2(-4580,1140),"span":1450,"layers":13,"floor":true,"ceiling":-740},
		{"name":"WestHall","origin":Vector2(-2900,1140),"span":960,"layers":12,"floor":true,"ceiling":-740},
		{"name":"CryoGallery","origin":Vector2(-1800,1140),"span":960,"layers":15,"floor":true,"ceiling":-740},
		{"name":"WestPitApproach","origin":Vector2(-700,1140),"span":960,"layers":13,"floor":true,"ceiling":-740},
		{"name":"PitWest","origin":Vector2(700,1310),"span":1050,"layers":12,"floor":false,"ceiling":-910},
		{"name":"PitEast","origin":Vector2(2000,1310),"span":1050,"layers":12,"floor":false,"ceiling":-910},
		{"name":"EastLanding","origin":Vector2(3300,1140),"span":900,"layers":13,"floor":true,"ceiling":-740},
		{"name":"AntennaGallery","origin":Vector2(4250,1140),"span":680,"layers":14,"floor":true,"ceiling":-740},
		{"name":"Awakening","origin":Vector2(4930,1140),"span":630,"layers":15,"floor":true,"ceiling":-740},
	],
	"Hanoi_R02": [
		{"name":"WestLadder","origin":Vector2(1040,1233),"span":570,"layers":13,"floor":true,"ceiling":-833},
		{"name":"AnalysisHall","origin":Vector2(1880,1140),"span":940,"layers":15,"floor":true,"ceiling":-740},
		{"name":"EastWetLab","origin":Vector2(3120,1140),"span":380,"layers":12,"floor":false,"ceiling":-740},
	],
	"Hanoi_R03": [
		{"name":"WestDataHall","origin":Vector2(80,220),"span":1120,"layers":13,"floor":true,"ceiling":-980},
		{"name":"EnergyChamber","origin":Vector2(1520,220),"span":1040,"layers":15,"floor":true,"ceiling":-980},
		{"name":"EasternServers","origin":Vector2(2660,220),"span":900,"layers":15,"floor":true,"ceiling":-980},
		{"name":"UpperReturn","origin":Vector2(80,-350),"span":800,"layers":15,"floor":true,"ceiling":-410},
	],
}
