import SwiftUI

struct ActivityIndicator: View {
    let title:String
    @State private var isAnimating: Bool = false
    @State var spinnerWidth = UIScreen.main.bounds.height * 0.05
    @State private var isSpinning = false
    
    var body: some View {
        HStack {
            Circle()
            .trim(from: 0, to: 0.7)
            .stroke(Color.blue, lineWidth: 3)
            .frame(width: 24, height: 24)
            .rotationEffect(.degrees(isSpinning ? 360 : 0))
            .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: isSpinning)
            .onAppear {
                isSpinning = true
            }
            Text(title)
        }

        .frame(width:.infinity, height: UIScreen.main.bounds.height * 0.01)
        .foregroundColor(Color.blue)
        .padding()
        .background(Color.white)
        .cornerRadius(4)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.blue, lineWidth: 1)
        )
    }
}
