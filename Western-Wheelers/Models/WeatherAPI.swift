//import Foundation
//import Combine
//
//struct WeatherResponse: Codable {
//    let cod: String
//    let message: Int
//    let cnt: Int
//    let list: [Forecast]
//}
//
//struct Forecast: Codable {
//    let dt: Int
//    let main: MainInfo
//    let weather: [WeatherCondition]
//    let clouds: Clouds
//    let wind: Wind
//    let visibility: Int
//    let pop: Double
//    let sys: Sys
//    let dtTxt: String
//    
//    enum CodingKeys: String, CodingKey {
//        case dt, main, weather, clouds, wind, visibility, pop, sys
//        case dtTxt = "dt_txt"
//    }
//}
//
//struct MainInfo: Codable {
//    let temp: Double
//    let feelsLike: Double
//    let tempMin: Double
//    let tempMax: Double
//    let pressure: Int
//    let seaLevel: Int
//    let grndLevel: Int
//    let humidity: Int
//    let tempKf: Double
//    
//    enum CodingKeys: String, CodingKey {
//        case temp
//        case feelsLike = "feels_like"
//        case tempMin = "temp_min"
//        case tempMax = "temp_max"
//        case pressure
//        case seaLevel = "sea_level"
//        case grndLevel = "grnd_level"
//        case humidity
//        case tempKf = "temp_kf"
//    }
//}
//
//struct WeatherCondition: Codable {
//    let id: Int
//    let main: String
//    let description: String
//    let icon: String
//}
//
//struct Clouds: Codable {
//    let all: Int
//}
//
//struct Wind: Codable {
//    let speed: Double
//    let deg: Int
//    let gust: Double
//}
//
//struct Sys: Codable {
//    let pod: String
//}
//
//class WeatherAPI  : NSObject, ObservableObject {
//    let weatherDaysLoaded = PassthroughSubject<Int?, Never>()
//    //var weatherData: WeatherData? = nil
//    var weatherData: WeatherResponse? = nil
//    
//    struct DayWeatherImage: Decodable {
//        var main: String
//        //var description: String
//        //var icon: String
//    }
//
////    struct Temp: Decodable {
////        var day: Float
////        //var min: Float
////        var max: Float
////    }
////    
////    struct DayWeather: Decodable {
////        var dt: Int
////        //var clouds: Float
////        //var uvi: Float
////        //var pressure: Int
////        //var rain: Float? // was there once but no longer??
////        var weather: [DayWeatherImage]
////        var temp: Temp
////    }
//
////    struct Current: Decodable {
////        var dt: Int
////        var temp: Float
////    }
////    struct WeatherData: Decodable {
////        var daily: [DayWeather]
////        //var current: Current
////    }
//    
//    func notifyObservers(count: Int) {
//        DispatchQueue.main.async {
//            self.weatherDaysLoaded.send(count)
//        }
//    }
//    
//    func load() {
//        //This free weather service is unreliable - dont error to user if it fails
//        //run in background thread to keep weather updates keep occuring and current
//        let dispatchQueue = DispatchQueue(label: "weather loader", qos: .background)
//        
//        dispatchQueue.async {
//            // Palo Alto lat, long locn
//            let key = Util.apiKey(key: "open_weather_api_key")
//            //let urlStr = "https://api.openweathermap.org/data/2.5/onecall?lat=37.4419&lon=-122.143&units=imperial&appid=\(key)"
//            ///Aug 2025 they changed the URL
//            let urlStr = "https://api.openweathermap.org/data/2.5/forecast?lat=37.4419&lon=-122.143&units=imperial&appid=\(key)"
//            let url = URL(string: urlStr)!
//            
//
//            let task = URLSession.shared.dataTask(with: url) { rawData, response, error in
//                if let error = error {
//                    Util.app().reportError(class_type: type(of: self),
//                                           context: "Error loading weather",
//                                           error: "\(error)", informUsers: false)
//                    return
//                }
//                
//                guard let http = response as? HTTPURLResponse else {
//                    Util.app().reportError(class_type: type(of: self),
//                                           context: "No HTTP response",
//                                           error: nil, informUsers: false)
//                    return
//                }
//                
//                guard (200...299).contains(http.statusCode) else {
//                    let body = rawData.flatMap { String(data: $0, encoding: .utf8) } ?? "<no body>"
//                    Util.app().reportError(class_type: type(of: self),
//                                           context: "Bad HTTP status loading weather \(http.statusCode)",
//                                           error: body, informUsers: false)
//                    return
//                }
//                
//                guard let rawData = rawData else {
//                    Util.app().reportError(class_type: type(of: self),
//                                           context: "No weather data bytes",
//                                           error: "no data", informUsers: false)
//                    return
//                }
//                
//                do {
//                    let decoder = JSONDecoder()
//                    decoder.keyDecodingStrategy = .useDefaultKeys
//                    
//                    let weather = try decoder.decode(WeatherResponse.self, from: rawData)
//                    DispatchQueue.main.async {
//                        self.notifyObservers(count: weather.list.count)
//                    }
//                } catch {
//                    Util.app().reportError(class_type: type(of: self),
//                                           context: "Cannot parse weather JSON",
//                                           error: "decode error: \(String(describing: error))\n",
//                                           informUsers: false)
//                }
//
//            }
//            task.resume()
//        }
//    }
//}
