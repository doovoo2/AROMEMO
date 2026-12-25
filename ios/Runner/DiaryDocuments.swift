import Flutter
import UIKit
import UniformTypeIdentifiers

@MainActor
final class DiaryDocuments: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
  private var pending: FlutterResult?
  private var picker: UIDocumentPickerViewController?
  private var transfer: DiaryTransfer?
  private let queue = DispatchQueue(label: "com.aromemo.diary.transfer", qos: .userInitiated)

  override init() {
    super.init()
    // 저장·불러오기와 같은 줄에서 하므로 지금 만드는 사본은 건드리지 않습니다.
    queue.async { DiaryTransfer.removeStaleExports() }
  }

  func pick(name: String?, save: Bool, result: @escaping FlutterResult) {
    guard pending == nil, let name, DiaryTransfer.validName(name) else {
      result(Self.error(.invalid))
      return
    }
    pending = result
    queue.async {
      let preparation = Result { try DiaryTransfer(name: name, save: save) }
      DispatchQueue.main.async {
        switch preparation {
        case .failure(let error):
          self.reply(.failure(error))
        case .success(let job):
          self.show(job)
        }
      }
    }
  }

  private func show(_ job: DiaryTransfer) {
    transfer = job
    guard let root = NativePresentation.presenter else {
      finish(.failure(DiaryTransfer.Failure.picker))
      return
    }
    let controller: UIDocumentPickerViewController
    if let export = job.export {
      // 이동해야 저장된 파일에 대한 보안 범위 URL을 받아 다시 읽을 수 있습니다.
      controller = UIDocumentPickerViewController(forExporting: [export], asCopy: false)
    } else {
      controller = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: false)
    }
    controller.delegate = self
    picker = controller
    NativePresentation.show(controller, from: root) { shown in
      guard self.picker === controller else { return }
      if shown {
        controller.presentationController?.delegate = self
      } else {
        self.finish(.failure(DiaryTransfer.Failure.picker))
      }
    }
    controller.presentationController?.delegate = self
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard controller === picker else { return }
    finish(.success(urls.first))
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    if controller === picker { finish(.success(nil)) }
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    if presentationController.presentedViewController === picker { finish(.success(nil)) }
  }

  // 취소·닫기 콜백이 겹쳐도 한 번만 처리합니다. 정리가 끝날 때까지 다음 요청은 받지 않습니다.
  private func finish(_ selection: Result<URL?, Error>) {
    guard let job = transfer else { return }
    transfer = nil
    picker = nil
    queue.async {
      let outcome = Result<Bool, Error> {
        defer { job.cleanup() }
        guard let url = try selection.get() else { return false }
        try job.complete(at: url)
        return true
      }
      DispatchQueue.main.async { self.reply(outcome) }
    }
  }

  private static func error(_ failure: DiaryTransfer.Failure) -> FlutterError {
    FlutterError(code: failure.rawValue, message: nil, details: nil)
  }

  private func reply(_ outcome: Result<Bool, Error>) {
    let result = pending
    pending = nil
    switch outcome {
    case .success(let ok): result?(ok)
    case .failure(let error): result?(Self.error(error as? DiaryTransfer.Failure ?? .io))
    }
  }
}
