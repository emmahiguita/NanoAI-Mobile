import Contacts
import ContactsUI
import Flutter
import UIKit

/// Expone la agenda permitida por iOS, sin inferir cuentas de WhatsApp.
internal final class NanoContactsHandler: NSObject, NanoChannelHandler, CNContactPickerDelegate {
  private weak var controller: FlutterViewController?
  private var channel: FlutterMethodChannel?
  private var pickerResult: FlutterResult?
  private let store = CNContactStore()
  private let queue = DispatchQueue(label: "dev.nanoai.contacts", qos: .userInitiated)

  /// Presenta el selector únicamente sobre el motor que recibe la llamada.
  init(controller: FlutterViewController) {
    self.controller = controller
    super.init()
  }

  /// Conserva el contrato de Flutter para contactos y selección individual.
  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.nanoai/contacts", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(FlutterMethodNotImplemented); return }
      switch call.method {
      case "getWhatsAppContacts": self.loadContacts(result: result)
      case "pickSingleContact": self.pickPhone(result: result)
      case "getInstalledWhatsAppPackages":
        let available = URL(string: "whatsapp://").map { UIApplication.shared.canOpenURL($0) } ?? false
        result(["personal": available, "business": false])
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Lee únicamente nombres y teléfonos autorizados y evita bloquear el primer cuadro.
  private func loadContacts(result: @escaping FlutterResult) {
    let status = CNContactStore.authorizationStatus(for: .contacts)
    let permitted: Bool
    if #available(iOS 18.0, *) { permitted = status == .authorized || status == .limited }
    else { permitted = status == .authorized }
    guard permitted else { result([]); return }
    queue.async { [store] in
      let keys: [CNKeyDescriptor] = [
        CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
        CNContactPhoneNumbersKey as CNKeyDescriptor,
        CNContactOrganizationNameKey as CNKeyDescriptor
      ]
      let request = CNContactFetchRequest(keysToFetch: keys)
      request.sortOrder = .userDefault
      do {
        var rows: [[String: Any]] = []
        try store.enumerateContacts(with: request) { contact, _ in
          rows.append(contentsOf: contact.phoneNumbers.compactMap {
            Self.phoneRow(contact, phone: $0.value)
          })
        }
        let contacts = rows
        DispatchQueue.main.async { result(contacts) }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: "CONTACTS_READ", message: "No se pudo leer la agenda de iOS.", details: nil))
        }
      }
    }
  }

  /// Permite seleccionar un teléfono puntual aunque no se haya autorizado la agenda.
  private func pickPhone(result: @escaping FlutterResult) {
    guard pickerResult == nil, let root = controller, root.viewIfLoaded?.window != nil else {
      result(nil)
      return
    }
    var presenter: UIViewController = root
    while let visible = presenter.presentedViewController, !visible.isBeingDismissed {
      presenter = visible
    }
    let picker = CNContactPickerViewController()
    picker.delegate = self
    picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
    picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
    picker.predicateForSelectionOfProperty = NSPredicate(format: "key == %@", CNContactPhoneNumbersKey)
    pickerResult = result
    presenter.present(picker, animated: true)
  }

  /// Regresa el único teléfono cuando el sistema permitió seleccionar el contacto entero.
  func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
    guard contact.isKeyAvailable(CNContactPhoneNumbersKey), contact.phoneNumbers.count == 1,
          let phone = contact.phoneNumbers.first?.value else { finishPicker(nil); return }
    finishPicker(Self.phoneRow(contact, phone: phone))
  }

  /// Conserva el número exacto elegido entre varios teléfonos de la misma persona.
  func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
    guard contactProperty.key == CNContactPhoneNumbersKey,
          let phone = contactProperty.value as? CNPhoneNumber else { finishPicker(nil); return }
    finishPicker(Self.phoneRow(contactProperty.contact, phone: phone))
  }

  /// Cancelar el selector completa la operación sin seleccionar destinatario.
  func contactPickerDidCancel(_ picker: CNContactPickerViewController) { finishPicker(nil) }

  /// Evita fabricar un JID o atribuir una cuenta a una entrada de la agenda.
  private static func phoneRow(_ contact: CNContact, phone: CNPhoneNumber) -> [String: Any]? {
    let number = phone.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !number.isEmpty else { return nil }
    let descriptor = CNContactFormatter.descriptorForRequiredKeys(for: .fullName)
    let name = contact.areKeysAvailable([descriptor])
      ? CNContactFormatter.string(from: contact, style: .fullName) : nil
    let organization = contact.isKeyAvailable(CNContactOrganizationNameKey) ? contact.organizationName : ""
    return [
      "id": contact.identifier, "name": name ?? (organization.isEmpty ? number : organization),
      "number": number, "jid": "", "isWhatsAppVerified": false,
      "verificationSource": "ios_address_book"
    ]
  }

  /// Consume una sola vez la respuesta aunque el motor se desconecte durante la hoja.
  private func finishPicker(_ row: [String: Any]?) {
    let result = pickerResult
    pickerResult = nil
    result?(row)
  }

  /// Retira el callback nativo cuando se desregistra el motor de Flutter.
  func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
    finishPicker(nil)
  }
}
