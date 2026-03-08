//
//  ScaleViewModel.swift
//  TrackWeight
//

import OpenMultitouchSupport
import SwiftUI
import Combine

@MainActor
final class ScaleViewModel: ObservableObject {
    @Published var currentWeight: Float = 0.0
    @Published var zeroOffset: Float = 0.0
    @Published var isListening = false
    @Published var hasTouch = false
    
    private let manager = OMSManager.shared
    private var task: Task<Void, Never>?
    private var rawWeight: Float = 0.0
    private var pressureHistory: [Float] = []
    private let historySize = 10
    
    func startListening() {
        if manager.startListening() {
            isListening = true
        }
        
        task = Task { [weak self, manager] in
            for await touchData in manager.touchDataStream {
                await MainActor.run {
                    self?.processTouchData(touchData)
                }
            }
        }
    }
    
    func stopListening() {
        task?.cancel()
        if manager.stopListening() {
            isListening = false
            hasTouch = false
            currentWeight = 0.0
        }
    }
    
    func zeroScale() {
        if hasTouch {
            // Use moving average to avoid click-force spike inflating the offset
            let avgWeight = pressureHistory.isEmpty ? rawWeight :
                pressureHistory.reduce(0, +) / Float(pressureHistory.count)
            zeroOffset = avgWeight
        }
    }
    
    private func processTouchData(_ touchData: [OMSTouchData]) {
        if touchData.isEmpty {
            hasTouch = false
            currentWeight = 0.0
            pressureHistory.removeAll()
        } else {
            hasTouch = true
            let totalPressure = touchData.map(\.pressure).reduce(0, +)
            
            // Maintain moving average
            pressureHistory.append(totalPressure)
            if pressureHistory.count > historySize {
                pressureHistory.removeFirst()
            }
            
            rawWeight = totalPressure
            let avgWeight = pressureHistory.reduce(0, +) / Float(pressureHistory.count)
            
            // Displayed weight uses the moving average for stability, matching Guided mode
            currentWeight = max(0, avgWeight - zeroOffset)
        }
    }
    
    deinit {
        task?.cancel()
        manager.stopListening()
    }
}