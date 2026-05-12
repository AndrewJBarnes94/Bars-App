//
//  ContentView.swift
//  FellasBarApp
//
//  Created by AJ Barnes on 1/22/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("Home")
                }

            FavoritesView()
                .tabItem {
                    Image(systemName: "heart.fill")
                    Text("Favorites")
                }
        }
        .tint(.orange)
    }
}

#Preview {
    ContentView()
        .environmentObject(VenueStore())
        .environmentObject(LocationManager())
}
