import SwiftUI
import Combine
import os.log

struct RideLevelsView: View {
    @StateObject var ridesLoader = RidesModel.instance
    @ObservedObject var publishedAppState = AppsPublishedState.instance
    
    @State var searchValue: String = ""
    @State var showInfo = false
    @State var searchActive: Bool
    
    let rideLevels = [RideLevel(label: "A"), RideLevel(label: "B"), RideLevel(label: "C"), RideLevel(label: "D"), RideLevel(label: "E"), RideLevel(label: "All")]
    
    func getInfo() -> String {
        var info = ""
        info = "Western Wheelers App Version "
        info += Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        info += ", Build:" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
        
        if let infoMsg = publishedAppState.infoMessage {
            info += "\n\n" + infoMsg
        }
        
        info += "\n\nRides loaded "+String(RidesModel.instance.publishedRides.count)

//        if let lastDate = ridesLoader.lastLoadDate {
//            let formatter = DateFormatter()
//            let fmt = "EEEE MMM d h:mm a"
//            formatter.dateFormat = fmt
//            // force 12-hour format even if they have 24 hour set on phone
//            formatter.setLocalizedDateFormatFromTemplate(fmt)
//            formatter.locale = Locale(identifier: "en_US")
//            let loadTime = formatter.string(from: lastDate)
//            info += "\nRides loaded at " + String(loadTime) //+" (#\(ridesLoader.rideListLoadsCount))"
//        }
        if RidersStats.instance.published_total_stats != nil {
            info += "\nRiders stats "+String(RidersStats.instance.published_total_stats!)
        }
        info += "\n\nThanks for using the Western Wheelers app and I hope you find it useful. Feel free to send any suggestions or new ideas to \ndavidmurphy1088@gmail.com"
        return info
    }

    var body: some View {
        ZStack {
            NavigationView {
                VStack(alignment: .center) {
                    Spacer()
                    HStack {
                        Text("Search")
                        TextField("search", text: $searchValue, onEditingChanged: {_ in
                        }, onCommit: {
                            if self.searchValue != "" {
                                self.searchActive = true
                            }
                        }
                        ).textFieldStyle(RoundedBorderTextFieldStyle()).frame(width: 300) //, height: 50)
                        //this nav link needs to be in the view for the onCommit
                        NavigationLink(destination: RideSetView(rideLevel: nil, searchTerm: self.searchValue), isActive: $searchActive) {
                            Text("Search Rides")
                        }
                        .hidden()
                        .frame(width: 0, height: 0)
                    }
                    
                    List(rideLevels) {level in
                        NavigationLink(destination: RideSetView(rideLevel: RideLevel(label: level.name), searchTerm: nil)) {
                            Text("\(level.name) Rides")
                        }
                    }.padding()
                    
                    Button(action: {
                        self.showInfo = true
                    }) {
                        Image(systemName: "info.circle.fill").resizable().frame(width:30.0, height: 30.0)
                    }
                    Spacer()
                }
                .navigationBarTitle("Ride Levels", displayMode: .inline)
                .actionSheet(isPresented: self.$showInfo) {
                    ActionSheet(
                        title: Text("App Information"),
                        //message: Text(" ,
                        message: Text(self.getInfo()),
                        buttons: [
                            .cancel {  },
                        ]
                    )
                }
                .navigationViewStyle(StackNavigationViewStyle())
            }
            .disabled(ridesLoader.publishedRides.count == 0)
            if let userMsg = publishedAppState.userMessage {
                VStack {
                    ActivityIndicator(title: userMsg)
                    Spacer()
                }
            }
        }
        .onAppear {
            //self.getInfo()
        }
    }
}

