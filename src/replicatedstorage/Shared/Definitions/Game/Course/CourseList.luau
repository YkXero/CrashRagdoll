--!strict

export type Course = {
	Order: number,
	DisplayName: string,
}

local CourseList: { [string]: Course } = {
	Highway = { Order = 1, DisplayName = "Highway" },
}

return CourseList
