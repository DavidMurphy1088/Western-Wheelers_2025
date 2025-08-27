import Foundation
import Combine
import SwiftUI
import os.log

class Rides : ObservableObject {
    public static var inst: Rides? = nil
    
    //published data for views
    @Published var rides:[Ride] = []
    var rideList:[Ride] = []
    @Published var publishedTotalRides: Int? = nil
    @Published var lastLoadDate:Date?
    @Published var rideListLoadsCount = 0
    
    //subject for subscribers
    public let ridesListSubject = PassthroughSubject<[Ride]?, Never>()
    //public let weatherLoadedSubject = PassthroughSubject<Bool, Never>()

    let ridesLoader = RidesLoader()
    let weatherLoader = WeatherAPI()
    let statsLoader = StatsLoader()

    var notifiedRidesLoaded:AnyCancellable? = nil
    var notifiedWeatherLoaded:AnyCancellable? = nil
    var imageLoadedCancel = [AnyCancellable]()

    var weatherImages = [String: ImageLoader]()
    var weatherDayData = [Date: WeatherAPI.DayWeather]()
    var weatherLoaded = false
    var ridesLoaded = false
    
    //map of ride events to ride with GPS link. All ride sessions from the same ride event have the same gps link
    var rideWithGPSlinkMap = [String: String]()
    var pagesLoaded = 0
    
    var apiPageFetchSkip = 0
    var apiAllPagesLoaded = false
    var apiAccountId:NSNumber?
    
    static func instance() -> Rides {
        if Rides.inst == nil {
            Rides.inst = Rides()
        }
        return Rides.inst!
    }
    
    func startLoader() {
        let serialQueue = DispatchQueue(label: "ride.loader")
        serialQueue.async {
            let waitTimeMinutes = 30
            let waitTimeSeconds = waitTimeMinutes * 60
            while true {
                Rides.inst!.loadRides()
                sleep(UInt32(waitTimeSeconds)) //dont remove sleep
            }
        }
    }
    func getLoadRidesURL() -> String {
        //Feb 8 2021, they say V2 solves it but it gives 403 permission err. account does not have perm 'event_view'
        //Feb 12 2021 - making the user account admin gives the account 'events_view' perms which is now required for V2
        //Feb 17 2021 - WA said filter applies to series start date, not event start date. So set filter to 01Jan of current year and tell
        //WW admins not to list ride series that span and end of year.
        guard let id = self.apiAccountId else {
            return ""
        }
        var url = "https://api.wildapricot.org/v2/accounts/\(id)/events"

        //The date must be Jan 01 of the current year.
        //The date filter causes rides in a series to be filtered by the start of their ride series date, not the ride data
        //Aug 2025 Wild Apricot changed the API so data must be gathered in pages. Hence the skip parameter.
        let formatter = DateFormatter()
        let startDate = Calendar.current.date(byAdding: .day, value: 0, to: Date())!
        formatter.dateFormat = "yyyy-01-01"

        let startDateStr = formatter.string(from: startDate)
        url = url + "?%24filter=StartDate%20gt%20\(startDateStr)"
        ///17Aug2025 Wild Apricot requires paged fetches of lists
        let maxPageSize = 100 ///WA imposed max page size
        url = url + "&%24top=\(maxPageSize)&%24skip=\(Rides.instance().apiPageFetchSkip)"
        return url
    }
    
    func loadRides() {
        ///17Aug2025 Paged fetches https://gethelp.wildapricot.com/en/articles/2911-preparing-your-api-integrations-for-pagination?utm_medium=email&_hsenc=p2ANqtz--7SEzc6CVLWOhl7w7RCjZCESvHxnKMr0fz1Ryn-9YZwr1kYmu7oc4MSJC73joxo9Efk-NvjQMOBE16vHDm2Q0SF45TJA&_hsmi=367805664&utm_content=367805664&utm_source=hs_email
        //cannot know whether rides or weather will load first
        self.notifiedWeatherLoaded = weatherLoader.weatherDaysLoaded.sink(receiveValue: { value in
            self.buildWeatherData()
            self.weatherLoaded = true
            if self.ridesLoaded {
                self.applyWeather(rideList: self.rides)
                self.ridesListSubject.send(self.rides)
            }
        })
        weatherLoaded = false
        ridesLoaded = false
        self.apiPageFetchSkip = 0
        self.rideList = []
        WAApi.instance().loadRides()
        weatherLoader.load()
    }
    
    func setRideList(rideList: [Ride]) {
        ridesLoaded = true
        DispatchQueue.main.async {
            Rides.inst?.rides = rideList
            Rides.inst?.publishedTotalRides = rideList.count
            Rides.inst?.lastLoadDate = Date()
            Rides.inst?.rideListLoadsCount += 1
            self.ridesListSubject.send(rideList)
        }
        pagesLoaded = 0
        loadRideWithGps(rides: rideList, index: 0)
    }
    
    func rideInRange(ride:Ride) -> Bool {
        var loadNext = false
        var days = 0.0
        let seconds = 0 - Date().timeIntervalSince(ride.dateTime)
        let hours = seconds / (60.0 * 60.0)
        days = hours / (24.0)
        if days < 15 {
            loadNext = true
        }
        return loadNext
    }
    
    func loadRideWithGps(rides:[Ride], index: Int) {
        let ride = rides[index]

        if self.rideWithGPSlinkMap[ride.eventId] != nil {
            ride.rideWithGpsLink = self.rideWithGPSlinkMap[ride.eventId]
            if index < rides.count - 1 {
                self.loadRideWithGps(rides: rides, index: index+1)
            }
            return
        }
        guard let url = URL(string: ride.rideUrl()) else {
            if index < rides.count - 1 {
                self.loadRideWithGps(rides: rides, index: index+1)
            }
            return
        }
        let request = URLRequest(url: url)
        
        //search ride page for a RideWithGps link
        if rideInRange(ride: ride) {
            pagesLoaded += 1
            DispatchQueue.global(qos: .background).async {
                URLSession.shared.dataTask(with: request) { data, response, error in
                    self.rideWithGPSlinkMap[ride.eventId] = nil
                    if error==nil && data != nil {
                        let linkSearch = "https://ridewithgps.com/routes"
                        let ridePage = String(decoding: data!, as: UTF8.self)
                        if ridePage.contains(linkSearch) {
                            let words = ridePage.components(separatedBy: " ")
                            for word in words {
                                if word.contains(linkSearch) {
                                    if word.hasPrefix("https://") {
                                        var id = ""
                                        for c in word {
                                            if c >= "0" && c <= "9" {
                                                id = id + String(c)
                                            }
                                        }
                                        let link = "\(linkSearch)/\(id)"
                                        ride.rideWithGpsLink = link
                                        DispatchQueue.main.async {
                                            self.ridesListSubject.send(self.rides)
                                        }
                                        self.rideWithGPSlinkMap[ride.eventId] = link
                                    }
                                }
                            }
                        }
                    }
                    if index < rides.count - 1 {
                        self.loadRideWithGps(rides: rides, index: index+1)
                    }
                    else {
                        print ("= DONE RWGPS ")
                    }
                }
                .resume()
            }
        }
        else {
            if index < rides.count - 1 {
                self.loadRideWithGps(rides: rides, index: index+1)
            }
            else {
                print ("= DONE RWGPS ")
            }
        }
    }

    // apply weather date for the ride's day if we have weather details
    func applyWeather(rideList:[Ride]) {
        var weather_dates = Array(weatherDayData.keys)
        weather_dates.sort()
        var applied = 0
        for ride in rideList {
            for weather_date in weather_dates {
                //Rides.show_date(d: weather_date, msg: "apply weather")
                // the weather date is the date/time they are forecasting the weather for - at this time its noon daily. (i.e. not the time they made the forecast)
                let diff = weather_date.timeIntervalSinceReferenceDate - ride.dateTime.timeIntervalSinceReferenceDate
                let hours_diff = Double(diff/(60 * 60)) // hours diff ride start vs time forecasted
                //is forecast between ride start and end?
                if hours_diff >= 0 && hours_diff < Ride.LONGEST_RIDE_IN_HOURS {
                    let dayWeather = weatherDayData[weather_date]
                    //let weather_day = day_weather!.temp.day
                    let weatherMax = dayWeather!.temp.max
                    let weatherDesc = dayWeather!.weather[0].main
                    //ride.weatherDisp = "  \(weatherDesc) \(String(format: "%.0f", weather_day))° \(String(format: "%.0f", weather_max))°  "
                    //max appears to be closer to weather underground day max
                    ride.weatherDisp = "  \(weatherDesc) \(String(format: "%.0f", weatherMax))° "
                    applied += 1
                    break
                }
            }
            if ride.weatherDisp == nil {
                if ride.isEveningRide() {
                    ride.weatherDisp = " Evening "
                }
            }
        }
        //self.weatherLoadedSubject.send(true)
    }
    
    //load weather dates and icon image from JSON for each day and dictionary of icon->image
    func buildWeatherData() {
        // build weather image loaders into a dictionary by icon name, clear, cloudy.. etc
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0) // RSS dates are in UTC
        formatter.dateFormat = "yyyy MM dd HH:mm:ss"
        if let data = weatherLoader.weatherData {
            for day in data.daily {
                let day_date_utc = Date(timeIntervalSince1970: TimeInterval(day.dt))
                weatherDayData[day_date_utc] = day
                //let icon = day.weather[0].icon
            }
        }
    }

}
