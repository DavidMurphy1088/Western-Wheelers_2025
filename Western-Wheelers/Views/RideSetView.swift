import SwiftUI
import Foundation
import Combine

//class RideSetModel : ObservableObject {
//    static var model = RideSetModel()
//    //update the view as rides change state - e.g. become underway or end
//    @Published private(set) var rideSetList:[Ride]?
//    private var loadedRides:[Ride]? = nil
//    private var rideListSubscriber:AnyCancellable? = nil
//    private var filterLevel:RideLevel?
//    private var filterSearchTerm:String?
//    
//    init() {
//        self.rideListSubscriber = Rides.instance().ridesListSubject.sink(receiveValue: { rides in
//            self.loadedRides = rides
//            self.filterRides()
//        })
//    }
//    
//    func setFilter(level:RideLevel?, searchTerm:String?) {
//        self.filterLevel = level
//        self.filterSearchTerm = searchTerm
//        self.loadedRides = Rides.instance().rides
//        self.filterRides()
//    }
//    
//    func filterRides () {
//        var rides:[Ride] = []
//        if loadedRides != nil {
//            for ride in loadedRides! {
//                if let search = filterSearchTerm {
//                    if ride.matchesSearchDescription(searchDesc: search) {
//                        rides.append(ride)
//                    }
//                }
//                else {
//                    if filterLevel == nil || filterLevel!.name == "All" || ride.getLevels().contains(filterLevel!.name) {
//                        rides.append(Ride(from: ride))
//                    }
//                }
//            }
//            DispatchQueue.main.async {
//                self.rideSetList = rides
//            }
//        }
//    }
//}

struct RideSetView: View {
    @ObservedObject var ridesPublishedState = RidesModel.instance
    //@StateObject var ridesPublishedState = RidesModel.instance
    @State var title: String?
    @Environment(\.colorScheme) var colorScheme

    private var searchLevel: RideLevel? = nil
    private var searchTerm:String? = nil
    
    init (rideLevel: RideLevel?, searchTerm: String?) {
        searchLevel = rideLevel
        self.searchTerm = searchTerm
    }
    
    func isDark() -> Bool {
        return colorScheme == .dark
    }
    
    func rideFontColor(ride:Ride) -> Color {
        if isDark() {
            return Color.white
        }
        let status = ride.activeStatus()
        if status == Ride.ActiveStatus.RecentlyClosed {
            return Color .gray
        }
        else {
            if status == Ride.ActiveStatus.Active {
                return Color .black
            }
            else {
                return Color .black
            }
        }
    }
    
    struct RideHeader: View {
        @State var ride:Ride
        @Environment(\.colorScheme) var colorScheme
        
        func rideFontWeight(ride:Ride) -> Font.Weight {
            let status = ride.activeStatus()
            if status == Ride.ActiveStatus.Active{
                return Font.Weight.semibold
            }
            else {
                if status == Ride.ActiveStatus.UpComing {
                    return Font.Weight.semibold
                }
                else {
                    return Font.Weight.regular
                }
            }
        }

        var body: some View {
            HStack {
                Text("\(ride.titleFull ?? "no title")")
                .font(.system(size: 18, weight: self.rideFontWeight(ride: ride), design: .default))
            }
        }
    }

    struct RideDetails: View {
        @State var ride:Ride
        @Environment(\.colorScheme) var colorScheme

        var body: some View {
            VStack (alignment: .leading) {
                HStack () {
                    Text("\(ride.dateDisp())")
                    Spacer()
                }
                //Text("\(ride.dataSource)").foregroundColor(.red)
                if ride.rideWithGpsLink != nil {
                    //Image("ride_with_gps").resizable().frame(width:15, height: 15)
                    Text("Ride With GPS")
                        .onTapGesture() {
                            UIApplication.shared.open(URL(string: ride.rideWithGpsLink!)!)
                        }
                        .foregroundColor(.blue)
                }
                if ride.activeStatus() == Ride.ActiveStatus.Active {
                    Text("Ride is underway")
                }

            }
            .font(.system(size: 14.0))
        }
    }
    
    func filterRide(ride: Ride, level:RideLevel?, searchTerm:String?) -> Bool {
        //var rides:[Ride] = []
//        if loadedRides != nil {
//            //for ride in loadedRides! {
                if let search = searchTerm {
                    if ride.matchesSearchDescription(searchDesc: search) {
                        //rides.append(ride)
                        return true
                    }
                }
                else {
                    if level == nil || level!.name == "All" || ride.getLevels().contains(level!.name) {
                        return true
                    }
                }

        return false
    }
    
    var body: some View {
        VStack {
            //Text("ctr: \(ridesPublishedState.listRefreshedCount)")
            List(RidesModel.instance.publishedRides) {
                ride in
                if filterRide(ride: ride, level:searchLevel, searchTerm: searchTerm) {
                    VStack {
                        NavigationLink(destination: RideWebView(model: WebViewModel(link: ride.rideUrl()))) {
                            VStack(alignment: HorizontalAlignment.leading) {
                                RideHeader(ride: ride)
                                RideDetails(ride: ride)
                            }
                            .foregroundColor(self.rideFontColor(ride: ride))
                        }
                    }
                }
            }
        }
        .onAppear() {
            //RidesModel.instance.setFilter(level: self.level, searchTerm: self.search)
            if searchLevel == nil {
                self.title = ""
            }
            else {
                self.title = searchLevel!.name
            }
        }
        .onAppear { print("   ============ 🔻 RideSetView appeared") }
        .onDisappear { print("   ============ 🔻RideSetView disappeared") }
    }
}
