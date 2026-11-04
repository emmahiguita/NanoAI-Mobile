package dev.nanoai.mobile.input

/**
 * QUÉ HACE: Repositorio curado de vocabulario de alta frecuencia para mensajería móvil en español e inglés.
 * CÓMO SE CONECTA: Leído por NanoDictionaryEngine para construir los índices O(1) en memoria.
 * POR QUÉ TOMA ESTAS DECISIONES: Separar el catálogo del motor mantiene ambos archivos estrictamente < 200 líneas (< 100 líneas).
 */
internal object NanoDictionaryWords {

    val words: List<String> = listOf(
        // Saludos, cortesía y tiempo
        "hola", "buenos", "días", "tardes", "noches", "gracias", "favor", "bienvenido", "saludos",
        "adiós", "hasta", "luego", "pronto", "mañana", "ayer", "hoy", "ahora", "siempre", "nunca",
        "tarde", "temprano", "momento", "tiempo", "semana", "mes", "año", "hora", "minuto", "segundo",
        "avísame", "aviso", "cuídate", "abrazos", "éxitos", "felicidades", "genial", "entendido",

        // Preguntas y pronombres
        "cómo", "dónde", "cuándo", "quién", "qué", "cuál", "cuánto", "porque", "porqué",
        "yo", "tú", "él", "ella", "nosotros", "ustedes", "ellos", "mí", "ti", "conmigo", "contigo",
        "este", "esta", "estos", "estas", "ese", "esa", "esos", "esas", "aquel", "aquello",
        "alguien", "nadie", "alguno", "ninguno", "cualquiera", "ambos", "mismo", "misma",

        // Afirmación, negación y conectores
        "claro", "seguro", "cierto", "exacto", "perfecto", "excelente", "correcto", "listo", "dale",
        "nada", "nadie", "nunca", "jamás", "pero", "aunque", "sino", "también", "además", "inclusive",
        "entonces", "luego", "después", "mientras", "durante", "según", "sobre", "entre", "hacia", "desde",
        "finalmente", "realmente", "obviamente", "seguramente", "quizás", "talvez", "apenas",

        // Verbos frecuentes
        "estoy", "estás", "está", "estamos", "están", "estaba", "estuve", "estar",
        "soy", "eres", "somos", "ser", "sido", "fue", "era", "será", "sería",
        "tengo", "tienes", "tiene", "tenemos", "tienen", "tenía", "tuve", "tener",
        "hago", "haces", "hace", "hacemos", "hacen", "hice", "hacer", "hecho",
        "voy", "vas", "vamos", "van", "fui", "fue", "ir", "yendo", "ido",
        "puedo", "puedes", "puede", "podemos", "pueden", "pude", "poder",
        "digo", "dices", "dice", "decimos", "dicen", "dije", "dicho", "decir",
        "quiero", "quieres", "quiere", "queremos", "quieren", "quise", "querer",
        "sé", "sabes", "sabe", "sabemos", "saben", "supe", "saber",
        "veo", "ves", "ve", "vemos", "ven", "vi", "visto", "ver", "mirar",
        "llego", "llegas", "llega", "llegamos", "llegan", "llegar", "llegó",
        "salgo", "sales", "sale", "salimos", "salen", "salir", "salió",
        "espero", "esperas", "espera", "esperamos", "esperar", "pensar", "pienso",
        "escribo", "escribes", "escribe", "escribir", "envío", "envías", "envía", "enviar",
        "recibo", "recibes", "recibe", "recibir", "comparto", "compartir", "descargar",

        // Trabajo, tecnología, reuniones y vida cotidiana
        "amigo", "familia", "casa", "trabajo", "oficina", "reunión", "mensaje", "llamada",
        "correo", "archivo", "documento", "adjunto", "enlace", "cuenta", "teléfono", "número",
        "proyecto", "tarea", "informe", "asistente", "sistema", "modelo", "servicio", "cliente",
        "equipo", "grupo", "acuerdo", "detalle", "solución", "problema", "respuesta", "pregunta",
        "pantalla", "teclado", "código", "aplicación", "red", "conexión", "datos", "batería",
        "seguridad", "privacidad", "inteligencia", "conversación", "contacto", "ubicación",

        // Cantidad, adjetivos y calificadores
        "mucho", "muchos", "mucha", "muchas", "poco", "pocos", "todo", "todos", "toda", "todas",
        "grande", "pequeño", "nuevo", "nueva", "bueno", "buena", "mejor", "mayor", "mismo", "misma",
        "rápido", "fácil", "difícil", "posible", "importante", "principal", "especial", "necesario",
        "urgente", "inmediato", "completo", "seguro", "activo", "disponible",

        // Vocabulario bilingüe / inglés común en mensajería
        "hello", "thanks", "please", "ready", "update", "meeting", "project", "tomorrow", "tonight",
        "welcome", "awesome", "great", "perfect", "good", "morning", "night", "later", "today",
        "message", "email", "phone", "check", "confirm", "review", "status", "working", "online",
        "offline", "download", "upload", "account", "profile", "support", "network", "device"
    )
}
