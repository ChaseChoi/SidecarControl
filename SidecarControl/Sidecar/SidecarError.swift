//
//  SidecarError.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Foundation

nonisolated enum SidecarError: LocalizedError {
    case frameworkUnavailable
    case symbolUnavailable(String)
    case unexpectedResponse(String)
    case deviceNotFound(String)
    case operationFailed(underlying: any Error)

    var errorDescription: String? {
        switch self {
        case .frameworkUnavailable:
            "The SidecarCore framework could not be loaded."
        case .symbolUnavailable(let symbol):
            "A required SidecarCore symbol is unavailable: \(symbol)."
        case .unexpectedResponse(let detail):
            "Unexpected response from SidecarCore: \(detail)."
        case .deviceNotFound(let name):
            "No reachable Sidecar device named \"\(name)\"."
        case .operationFailed(let underlying):
            underlying.localizedDescription
        }
    }
}
