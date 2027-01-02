//
//  APISetupView.swift
//  recipeasy
//
//  Created by Simon Erlic on 2024-11-22.
//

import SwiftUI

struct APISetupView: View {
    @Binding var showingSettings: Bool
    @Binding var showingSubscription: Bool
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "wand.and.stars")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
                .padding()
                .background(Color.secondary.opacity(0.1))
                .clipShape(Circle())
            
            Text("Unlock AI recipes")
                .font(.title2.bold())
                .accessibilityIdentifier("ai-setup-required")
            
            Text("Subscribe, or add your OpenAI key.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            
            VStack(spacing: 12) {
                Button {
                    showingSubscription = true
                } label: {
                    Label("Subscribe", systemImage: "star.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                Button {
                    showingSettings = true
                } label: {
                    Label("Add API key", systemImage: "key")
                        .font(.headline)
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.top)
        }
        .padding()
        .frame(maxWidth: 400)
    }
}
