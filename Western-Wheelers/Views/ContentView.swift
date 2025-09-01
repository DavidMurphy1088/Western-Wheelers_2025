import SwiftUI
import Combine

struct ContentView: View {
    
    //@ObservedObject publishedState = RidesPublishedState.instance
    //The issue occurs because @ObservedObject doesn't guarantee view identity stability. When the observed object changes, SwiftUI may recreate the view hierarchy, dismissing any presented navigation.
   
    var ridesModel = RidesModel.instance
    @ObservedObject var app = Util.app()
    @State private var errShowing = false
    @State var searchActive = false
    
    init () {
        //required to stop the starting spinner
        ridesModel.startLoader()
    }

    var ContentsView: some View {
        TabView {
            RideLevelsView(searchActive: searchActive).tabItem { VStack {
                Text("Rides")
                Image("tab-icon-bike")
            }}
            ///Try to keep ContentView from redrawing RideLevelsView when ContentViews state changes
            .id("RideLevelsView")
            
//            SignedInView().tabItem { VStack {
//                Text("SignIn")
//                Image("tab-icon-bike")
//            }}
            
            PeopleListView()
            .tabItem { VStack {
                Text("People")
                Image("tab-icon-people")
                }}//.padding().tag(1)
                        
            RiderStatisticsView().tabItem { VStack {
                Text("Rider Stats")
                Image("tab-icon-stats")
            }}//.padding().tag(2)

            QuizView().tabItem { VStack {
                Text("Game")
                Image("tab-icon-quiz")
                }}//.padding().tag(3)

            LeaderStatisticsView().tabItem { VStack {
                Text("Leader Stats")
                Image("tab-icon-leader-stats")
            }}//.padding().tag(4)
         }
    }

    var body: some View {
            ContentsView

//                else {
//                    VStack {
//                        Text("Sorry, cannot load any rides.")
//                        Text("Maybe you have no internet connection?")
//                        Image(systemName: "wifi.exclamationmark").resizable().frame(width:60.0, height: 60.0)
//                    }
//                }
//            }
        .onReceive(app.$userMessage) {msg in
            if msg != nil {
                self.errShowing = true
            }
        }
        .sheet(isPresented: self.$errShowing) {
            Button(action: {
                self.app.clearError()
                self.errShowing.toggle()
            }) {
                VStack {
                    if let userMessage = Util.app().userMessage {
                        Text("\(userMessage)").font(Font .footnote).foregroundColor(Color .blue).fontWeight(.bold)
                    }
                    else {
                        Text("An unexpected error occured").font(.headline)
                        Text("Please restart the app and/or check your internet connection").font(Font .footnote).foregroundColor(Color .black)
                    }
                    Text("")
                    Text("OK")
                }
            }
        }
    }
}


