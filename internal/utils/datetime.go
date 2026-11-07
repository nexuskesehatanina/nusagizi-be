package utils

import "time"

var jakartaLocation = loadJakartaLocation()

func loadJakartaLocation() *time.Location {
	location, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		return time.FixedZone("WIB", 7*60*60)
	}
	return location
}

// WIB returns the application's canonical Indonesian Western Time location.
func WIB() *time.Location { return jakartaLocation }

// NowWIB returns the current instant represented in WIB.
func NowWIB() time.Time { return time.Now().In(jakartaLocation) }

// StartOfDayWIB returns midnight of the given instant's calendar day in WIB.
func StartOfDayWIB(value time.Time) time.Time {
	local := value.In(jakartaLocation)
	return time.Date(local.Year(), local.Month(), local.Day(), 0, 0, 0, 0, jakartaLocation)
}

// TodayWIB returns the start of today's calendar day in WIB.
func TodayWIB() time.Time { return StartOfDayWIB(time.Now()) }

// CurrentMonthWIB returns the start and exclusive end of the current WIB month.
func CurrentMonthWIB() (time.Time, time.Time) {
	now := NowWIB()
	start := time.Date(now.Year(), now.Month(), 1, 0, 0, 0, 0, jakartaLocation)
	return start, start.AddDate(0, 1, 0)
}
