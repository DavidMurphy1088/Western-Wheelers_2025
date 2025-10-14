import Foundation
import Combine
import SwiftUI
import os.log

class RidesModel: ObservableObject {
    public static let instance: RidesModel = RidesModel()
    
    //@Published var listRefreshedCount = 0
    
    var lastLoadDate:Date? = nil
    //let ridesPublishedState = RidesPublishedState.instance
    let appPublishedState = AppsPublishedState.instance
    
    @Published var publishedRides:[Ride] = []
    var pagedRidesList:[Ride] = []
    
    //subject for subscribers
    //public let ridesListSubject = PassthroughSubject<[Ride]?, Never>()

    let statsLoader = StatsLoader()

    var notifiedRidesLoaded:AnyCancellable? = nil
    var notifiedWeatherLoaded:AnyCancellable? = nil
    var imageLoadedCancel = [AnyCancellable]()

    var weatherImages = [String: ImageLoader]()
    //var weatherDayData = [Date: WeatherAPI.DayWeather]()
    //var weatherDayData = [Date: Forecast]()
    //var weatherLoaded = false
    //var ridesLoaded = false
    
    //map of ride events to ride with GPS link. All ride sessions from the same ride event have the same gps link
    var rideWithGPSlinkMap = [String: String]()
    var rideWithGPSpagesLoaded = 0
    
    var apiPageFetchSkip = 0
    var apiAllPagesLoaded = false
    var ridesLoadStartTime:Date = Date()
    let apiPageSize = 100
    var webPagesReadforGPSLink = 0
    var loadedRidesFromLocal = false
    
    func startLoader() {
        let serialQueue = DispatchQueue(label: "ride.loader")
        serialQueue.async { [self] in
            let waitTimeMinutes = 30
            //let waitTimeSeconds = waitTimeMinutes * 60
            //while true {
                //Rides.inst!.
        loadRides()
                //sleep(UInt32(waitTimeSeconds)) //dont remove sleep
            //}
        }
    }
    
    func loadRides() {
        ///17Aug2025 Paged fetches https://gethelp.wildapricot.com/en/articles/2911-preparing-your-api-integrations-for-pagination?utm_medium=email&_hsenc=p2ANqtz--7SEzc6CVLWOhl7w7RCjZCESvHxnKMr0fz1Ryn-9YZwr1kYmu7oc4MSJC73joxo9Efk-NvjQMOBE16vHDm2Q0SF45TJA&_hsmi=367805664&utm_content=367805664&utm_source=hs_email
        //cannot know whether rides or weather will load first
        //Aug 2025 Weather changed API, too much time to fix
//        self.notifiedWeatherLoaded = weatherLoader.weatherDaysLoaded.sink(receiveValue: { value in
//            self.buildWeatherData()
//            self.weatherLoaded = true
//            if self.ridesLoaded {
//                self.applyWeather(rideList: self.rides)
//                self.ridesListSubject.send(self.rides)
//            }
//        })
        //weatherLoaded = false

        self.apiPageFetchSkip = 0
        webPagesReadforGPSLink = 0
        self.pagedRidesList = []
        self.loadedRidesFromLocal = false
        if let localSavedRides = self.loadFromLocal() {
            self.loadedRidesFromLocal = true
            for ride in localSavedRides {
                ride.dataSource = "local"
            }
            setAppsRideList("From local", rideList: localSavedRides, fromLocal: true)
        }
        let api = WAApi.instance
        appPublishedState.setUserMessage("Authenticating...", userMsg: !self.loadedRidesFromLocal)
        self.ridesLoadStartTime = Date()
        
        api.apiGetPerms("apiGetPerms") {
            self.appPublishedState.setUserMessage(self.loadedRidesFromLocal ? "Updating Ride List" : "Loading Rides", userMsg: !self.loadedRidesFromLocal)
            let url = self.getLoadRidesURL()
            api.apiCall("LoadRides", url: url, completion: {jsonData, rawData in
                self.parseRides(jsonData: jsonData, raw: rawData)
            })
        }
    }
    
    func debug11(_ ctx:String, _ rides:[Ride], _ search:String, _ cnt:Int?) {
        print("===== Debug", ctx)
        var c = 0
        for r in rides {

            if let title = r.titleFull {
                if title.range(of: search, options: .caseInsensitive) != nil {
                    print("🟢 ", r.titleFull, "eventid", r.eventId, "datetime", r.dateTime,  "session", r.sessionId)
                }
            }

            //print("eventid", r.eventId, "datetime", r.dateTime, r.titleFull, "session", r.sessionId)
            c += 1
            if let cnt = cnt {
                if c > cnt {
                    //break
                }
            }
        }
    }
    
    func setAppsRideList(_ ctx:String, rideList:[Ride], fromLocal:Bool) {
        var activeRides:[Ride] = []
        for ride in rideList {
            if ride.activeStatus() != Ride.ActiveStatus.Past {//} && ride.activeStatus() != Ride.ActiveStatus.RecentlyClosed {
                activeRides.append(ride)
            }
        }

        let dateSortedRides = activeRides.sorted(by: {
            $0.dateTime < $1.dateTime
        })
        
        let diffSeconds = Date().timeIntervalSince(self.ridesLoadStartTime)
        var msg = "Loaded ride list, ctx:\(ctx), count:\(dateSortedRides.count) in secs:\(String(format: "%.2f", diffSeconds))"
        msg += "\tfirstRideDate: \(dateSortedRides[0].dateTime) "
        msg += "\tlastRideDate: \(dateSortedRides[dateSortedRides.count-1].dateTime)"
        Util.app().log(self, msg)
        
        self.publishedRides = dateSortedRides

        DispatchQueue.main.async { [self] in
            updateRidesWithRideWithGpsService(rides: self.publishedRides, index: 0)
            DispatchQueue.main.async {
//                if fromLocal {
//                    self.publishedState.publishedTotalRides = dateSortedRides.count
//                }
                //self.publishedState.listRefreshedCount += 1
                //state.lastLoadDate = Date()
            }
            //self.lastLoadDate = Date()
        }
//        DispatchQueue.main.async {
//            self.publishedState.setUserMessage(nil)
//            self.publishedState.listRefreshedCount += 1
//        }
        self.saveToLocal(rides: rideList)
        rideWithGPSpagesLoaded = 0
        self.appPublishedState.setUserMessage(nil, userMsg: !self.loadedRidesFromLocal)
    }
    
    func getLoadRidesURL() -> String {
        //Feb 8 2021, they say V2 solves it but it gives 403 permission err. account does not have perm 'event_view'
        //Feb 12 2021 - making the user account admin gives the account 'events_view' perms which is now required for V2
        //Feb 17 2021 - WA said filter applies to series start date, not event start date. So set filter to 01Jan of current year and tell
        //WW admins not to list ride series that span and end of year.
        let id = WAApi.instance.accountId
        var url = "https://api.wildapricot.org/v2/accounts/\(id)/events"

        //The date must be Jan 01 of the current year.
        //The date filter causes rides in a series to be filtered by the start of their ride series date, not the ride data
        //Aug 2025 Wild Apricot changed the API so data must be gathered in pages. Hence the skip parameter.
        
        let formatter = DateFormatter()
        var startDate:Date
        if true {
            startDate = Calendar.current.date(byAdding: .day, value: 0, to: Date())!
            formatter.dateFormat = "yyyy-01-01"
        }
        else {
            let backDays = 1.0
            startDate = Date().addingTimeInterval(backDays * -24 * 60 * 60)
            formatter.dateFormat = "yyyy-MM-dd"
        }
        let startDateStr = formatter.string(from: startDate)
        url = url + "?%24filter=StartDate%20gt%20\(startDateStr)"
        
        ///17Aug2025 Wild Apricot requires paged fetches of lists
        url = url + "&%24top=\(self.apiPageSize)&%24skip=\(RidesModel.instance.apiPageFetchSkip)"
        return url
    }
            
    func parseRides(jsonData: Any, raw: Data) {
        var rideList = [Ride]()
        var eventCount = 0
        let loadedCount = RidesModel.instance.apiPageFetchSkip
        //RidesModel.instance.setUserMessage("Loaded \(String(loadedCount)) Rides...")
        if let events = try! JSONSerialization.jsonObject(with: raw, options: []) as? [String: Any] {
            //dict with one entry for 'events'
            for (_, val) in events {
                let rides = val as! NSArray
                for rideData in rides {
                    eventCount += 1
                    let rideDict = rideData as! NSDictionary
                    if let accessLevel = rideDict["AccessLevel"] {
                        let accessLevel = accessLevel as! String
                        if accessLevel != "Public" {
                            continue
                        }
                    }
                    let ride = Ride(src: "network")
                    
                    ride.titleFull = ""
                    //some rides have an array of sessions. Each must be listed separately in the app
                    var sessions:[Ride] = []
                    for (attr, value) in rideDict {
                        let key = attr as! String
                        if key == "Name" {
                            let title = value as! String
                            ride.titleFull = title
                        }

                        if key == "StartDate" {
                            if let speced = rideDict["StartTimeSpecified"] {
                                let on = speced as! Int
                                if on == 0 {
                                    ride.timeWasSpecified = false
                                }
                            }
                            ride.dateTime = WAApi.instance.dateFromJSON(dateStr: value as! String)
                        }
                        if key == "Url" {
                            ride.url = value as? String
                        }
                        if key == "Sessions" {
                            let eventSessions = value as! NSArray
                            for sess in eventSessions {
                                let sessRide = Ride(src: "network session")
                                let sessionAttributes = sess as! NSDictionary
                                for (sAttr, sValue) in sessionAttributes {
                                    let skey = sAttr as! String
                                    if skey == "StartDate" {
                                        sessRide.dateTime = WAApi.instance.dateFromJSON(dateStr: sValue as! String)
                                    }
                                }
                                //print(" == session for \(ride.titleFull)", sessRide.dateTime)
                                sessions.append(sessRide)
                            }
                        }
                        if key == "Id" {
                            ride.eventId = "\(value)"
                        }
                    }
//                    if let title = ride.titleFull {
//                        if title.range(of: "2nd Sunday", options: .caseInsensitive) != nil {
//                            print("===", ride.titleFull)
//                        }
//                    }
                    if sessions.count > 0 {
                        var sessionNum = 0
                        for session in sessions {
                            session.titleFull = ride.titleFull
                            session.eventId = ride.eventId
                            session.sessionId = sessionNum
                            rideList.append(session)
                            sessionNum += 1
//                            if let title = ride.titleFull {
//                                if title.range(of: "2nd SUNDAY J", options: .caseInsensitive) != nil {
//                                    print(session.titleFull, "🟢 eventid", session.eventId, "datetime", session.dateTime,  "session", session.sessionId)
//                                }
//                            }
                        }
                    }
                    else {
                        rideList.append(ride)
                    }
                }
            }
        }

        if eventCount == self.apiPageSize {
            RidesModel.instance.pagedRidesList.append(contentsOf: rideList)
            RidesModel.instance.apiPageFetchSkip += eventCount
            let url = RidesModel.instance.getLoadRidesURL()
            if !loadedRidesFromLocal {
                self.appPublishedState.setUserMessage("Loaded \(RidesModel.instance.pagedRidesList.count) Rides", userMsg: !self.loadedRidesFromLocal)
            }
            WAApi.instance.apiCall("LoadRides(nextpage)", url: url, completion: parseRides)
        }
        else {
            RidesModel.instance.pagedRidesList.append(contentsOf: rideList)
            //debug1("lastpaged call", rideList, "2nd SUNDAY J", 700)
            setAppsRideList("from network via API", rideList: RidesModel.instance.pagedRidesList, fromLocal: false)
            //debug1("all rides", RidesModel.instance.pagedRidesList, "mooch", 700)
        }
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
    
    func updateRidesWithRideWithGpsService(rides:[Ride], index: Int) {
        ///Update the ride object with the Ride With GPS link if the ride page contains that link
        guard index < rides.count else {
            return
        }
        let ride = rides[index]

        if self.rideWithGPSlinkMap[ride.eventId] != nil {
            ///Set all ride sessions with the same GPS link
            ride.rideWithGpsLink = self.rideWithGPSlinkMap[ride.eventId]
            if index < rides.count - 1 {
                self.updateRidesWithRideWithGpsService(rides: rides, index: index+1)
            }
            return
        }
        guard let url = URL(string: ride.rideUrl()) else {
            if index < rides.count - 1 {
                self.updateRidesWithRideWithGpsService(rides: rides, index: index+1)
            }
            return
        }
        let ridePageRequest = URLRequest(url: url)
        
        //search ride page for a RideWithGps link
        if rideInRange(ride: ride) {
            rideWithGPSpagesLoaded += 1
            DispatchQueue.global(qos: .background).async {
                URLSession.shared.dataTask(with: ridePageRequest) { data, response, error in
                    ///Look for the Ride With GPS Link in the WW ride page
                    self.rideWithGPSlinkMap[ride.eventId] = nil
                    if error==nil && data != nil {
                        self.webPagesReadforGPSLink += 1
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
//                                        DispatchQueue.main.async {
//                                            self.ridesListSubject.send(self.rides)
//                                        }
                                        self.rideWithGPSlinkMap[ride.eventId] = link
                                    }
                                }
                            }
                        }
                    }
                    if index < rides.count - 1 {
                        self.updateRidesWithRideWithGpsService(rides: rides, index: index+1)
                    }
                    else {
                        Util.app().log(self,"Completed setting ride GPS's, read \(self.webPagesReadforGPSLink) WW HTML pages")
                    }
                }
                .resume()
            }
        }
        else {
            if index < rides.count - 1 {
                self.updateRidesWithRideWithGpsService(rides: rides, index: index+1)
            }
            else {
                Util.app().log(self,"Completed setting ride GPS's, read \(self.webPagesReadforGPSLink) WW HTML pages")
            }
        }
    }
    
    func saveToLocal(rides: [Ride]) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(rides)
            
            UserDefaults.standard.set(data, forKey: "rides")
            Util.app().log(self, "Saved to local \(rides.count) rides, size:\(data.count)")
            //debug1("saveToLocal", rides, 8)
        } catch {
            Util.app().reportError(class_type: type(of: self), context: "Save rides to local", error: error.localizedDescription)
        }
    }

    func loadFromLocal() -> [Ride]? {
        if let data = UserDefaults.standard.data(forKey: "rides") {
            do {
                let decoder = JSONDecoder()
                let rides = try decoder.decode([Ride].self, from: data)
                Util.app().log(self, "Loaded from local \(rides.count) rides, size:\(data.count)")
                return rides
            }
            catch {
                Util.app().reportError(class_type: type(of: self), context: "Load rides from local", error: error.localizedDescription)
            }
        }
        return nil
    }

//    // apply weather date for the ride's day if we have weather details
//    func applyWeather(rideList:[Ride]) {
//        
//        var weather_dates = Array(weatherDayData.keys)
//        print("=====", weather_dates)
//        weather_dates.sort()
//        var applied = 0
//        for ride in rideList {
//            for weather_date in weather_dates {
//                //Rides.show_date(d: weather_date, msg: "apply weather")
//                // the weather date is the date/time they are forecasting the weather for - at this time its noon daily. (i.e. not the time they made the forecast)
//                let diff = weather_date.timeIntervalSinceReferenceDate - ride.dateTime.timeIntervalSinceReferenceDate
//                let hours_diff = Double(diff/(60 * 60)) // hours diff ride start vs time forecasted
//                //is forecast between ride start and end?
//                if hours_diff >= 0 && hours_diff < Ride.LONGEST_RIDE_IN_HOURS {
//                    let dayWeather = weatherDayData[weather_date]
//                    //let weather_day = day_weather!.temp.day
//                    let weatherMax = dayWeather!.temp.max
//                    let weatherDesc = dayWeather!.weather[0].main
//                    //ride.weatherDisp = "  \(weatherDesc) \(String(format: "%.0f", weather_day))° \(String(format: "%.0f", weather_max))°  "
//                    //max appears to be closer to weather underground day max
//                    ride.weatherDisp = "  \(weatherDesc) \(String(format: "%.0f", weatherMax))° "
//                    applied += 1
//                    break
//                }
//            }
//            if ride.weatherDisp == nil {
//                if ride.isEveningRide() {
//                    ride.weatherDisp = " Evening "
//                }
//            }
//        }
//    }
    
    //load weather dates and icon image from JSON for each day and dictionary of icon->image
//    func buildWeatherData() {
//        // build weather image loaders into a dictionary by icon name, clear, cloudy.. etc
//        let formatter = DateFormatter()
//        formatter.timeZone = TimeZone(secondsFromGMT: 0) // RSS dates are in UTC
//        formatter.dateFormat = "yyyy MM dd HH:mm:ss"
//        if let data = weatherLoader.weatherData {
//            for day in data.list {
//                let day_date_utc = Date(timeIntervalSince1970: TimeInterval(day.dt))
//                print("=====", day)
//                weatherDayData[day_date_utc] = day
//            }
//        }
//    }

}
