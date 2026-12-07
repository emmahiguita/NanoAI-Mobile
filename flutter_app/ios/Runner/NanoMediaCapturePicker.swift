import UIKit
import VisionKit

/// Presenta cámara y escáner de documentos con delegados retenidos por el handler.
///
/// QUÉ HACE: envuelve `UIImagePickerController` y `VNDocumentCameraViewController`
/// en una sola API de completion. El handler conserva la instancia mientras el
/// controlador del sistema está visible, porque `delegate` es una referencia débil.
/// CÓMO SE CONECTA: `NanoMediaCaptureHandler` llama a `presentCamera` o
/// `presentDocument` y recibe imágenes o un error tipado.
/// POR QUÉ: UIKit y VisionKit solo entregan resultados por delegado; centralizar
/// aquí evita duplicar estado y mantiene el handler por debajo de 199 líneas.
internal final class NanoMediaCapturePicker: NSObject,
  UIImagePickerControllerDelegate,
  UINavigationControllerDelegate,
  VNDocumentCameraViewControllerDelegate {

  private var finishPhoto: ((Result<UIImage, Failure>) -> Void)?
  private var finishDocument: ((Result<[UIImage], Failure>) -> Void)?

  /// Abre la cámara del sistema y entrega la foto confirmada.
  func presentCamera(
    from host: UIViewController,
    completion: @escaping (Result<UIImage, Failure>) -> Void
  ) {
    finishPhoto = completion
    let picker = UIImagePickerController()
    picker.sourceType = .camera
    picker.cameraCaptureMode = .photo
    picker.delegate = self
    host.present(picker, animated: true)
  }

  /// Abre el escáner de VisionKit y entrega todas las páginas confirmadas.
  func presentDocument(
    from host: UIViewController,
    completion: @escaping (Result<[UIImage], Failure>) -> Void
  ) {
    guard VNDocumentCameraViewController.isSupported else {
      completion(.failure(.unsupported))
      return
    }
    finishDocument = completion
    let scanner = VNDocumentCameraViewController()
    scanner.delegate = self
    host.present(scanner, animated: true)
  }

  /// Libera los cierres pendientes cuando el motor de Flutter se desmonta.
  func cancel() {
    finishPhoto = nil
    finishDocument = nil
  }

  func imagePickerController(
    _ picker: UIImagePickerController,
    didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
  ) {
    let image = info[.originalImage] as? UIImage
    let finish = finishPhoto
    finishPhoto = nil
    picker.dismiss(animated: true) {
      guard let image else { finish?(.failure(.empty)); return }
      finish?(.success(image))
    }
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    let finish = finishPhoto
    finishPhoto = nil
    picker.dismiss(animated: true) { finish?(.failure(.cancelled)) }
  }

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController,
    didFinishWith scan: VNDocumentCameraScan
  ) {
    let images = (0..<scan.pageCount).map { scan.imageOfPage(at: $0) }
    let finish = finishDocument
    finishDocument = nil
    controller.dismiss(animated: true) {
      guard !images.isEmpty else { finish?(.failure(.empty)); return }
      finish?(.success(images))
    }
  }

  func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
    let finish = finishDocument
    finishDocument = nil
    controller.dismiss(animated: true) { finish?(.failure(.cancelled)) }
  }

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController,
    didFailWithError error: Error
  ) {
    let finish = finishDocument
    finishDocument = nil
    controller.dismiss(animated: true) { finish?(.failure(.failed)) }
  }

  /// Motivos acotados que el handler traduce a códigos Flutter estables.
  enum Failure: Error { case cancelled, empty, unsupported, failed }
}
