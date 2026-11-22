part of 'nano_domain_tool_schemas.dart';

// Esquemas de herramientas de sistema operativo: Android, Linux Terminal y Hardware.
extension _NanoDomainToolSchemasOs on NanoDomainToolSchemas {
  static List<Map<String, dynamic>> _osSchemasFor(NanoIntentDomain domain) {
    switch (domain) {
      case NanoIntentDomain.android:
        return const [
          {
            'name': 'tap',
            'description': 'Tap on a UI element on screen by text label or selector',
            'parameters': {
              'type': 'object',
              'properties': {
                'selector': {'type': 'string', 'description': 'Text label or ID to tap'},
              },
              'required': ['selector'],
            },
          },
          {
            'name': 'write',
            'description': 'Type text into an active input field',
            'parameters': {
              'type': 'object',
              'properties': {
                'selector': {'type': 'string', 'description': 'Input field label'},
                'text': {'type': 'string', 'description': 'Text to type'},
              },
              'required': ['text'],
            },
          },
          {
            'name': 'launch_app',
            'description': 'Launch an installed Android application',
            'parameters': {
              'type': 'object',
              'properties': {
                'package': {'type': 'string', 'description': 'App package or display name'},
              },
              'required': ['package'],
            },
          },
          {
            'name': 'back',
            'description': 'Press system back button',
            'parameters': {'type': 'object', 'properties': {}},
          },
          {
            'name': 'home',
            'description': 'Go to Android home screen',
            'parameters': {'type': 'object', 'properties': {}},
          },
          {
            'name': 'screen',
            'description': 'Capture or inspect current screen content',
            'parameters': {'type': 'object', 'properties': {}},
          },
        ];

      case NanoIntentDomain.terminal:
        return const [
          {
            'name': 'linux.run',
            'description': 'Execute a shell command inside the local sandbox',
            'parameters': {
              'type': 'object',
              'properties': {
                'command': {'type': 'string', 'description': 'Shell command string to run'},
              },
              'required': ['command'],
            },
          },
          {
            'name': 'linux.readFile',
            'description': 'Read file content from filesystem',
            'parameters': {
              'type': 'object',
              'properties': {
                'path': {'type': 'string', 'description': 'Absolute or relative file path'},
              },
              'required': ['path'],
            },
          },
          {
            'name': 'linux.writeFile',
            'description': 'Write text content to a file in filesystem',
            'parameters': {
              'type': 'object',
              'properties': {
                'path': {'type': 'string', 'description': 'Target file path'},
                'content': {'type': 'string', 'description': 'Content to write'},
              },
              'required': ['path', 'content'],
            },
          },
        ];

      case NanoIntentDomain.system:
        return const [
          {
            'name': 'device.set_alarm',
            'description': 'Set an alarm or timer on device',
            'parameters': {
              'type': 'object',
              'properties': {
                'hour': {'type': 'integer', 'description': 'Hour (0-23)'},
                'minutes': {'type': 'integer', 'description': 'Minutes (0-59)'},
                'message': {'type': 'string', 'description': 'Alarm label or title'},
              },
              'required': ['hour', 'minutes'],
            },
          },
          {
            'name': 'device_state',
            'description': 'Get device battery, network and hardware state',
            'parameters': {'type': 'object', 'properties': {}},
          },
          {
            'name': 'dev.diagnostics',
            'description': 'Run system diagnostics and verify sensor status',
            'parameters': {'type': 'object', 'properties': {}},
          },
        ];

      case NanoIntentDomain.messaging:
      case NanoIntentDomain.browser:
      case NanoIntentDomain.generalLlm:
        return const [];
    }
  }
}
