// GENERADO por scripts/demo/gen_dart.py: catálogo ficticio de la demo web.
// Artistas, títulos, letras, portadas y música son inventados.

// ignore_for_file: prefer_single_quotes

const demoArtists = <Map<String, Object>>[
  {'id': "ar1", 'name': "Luna Arcade", 'style': "synth", 'listeners': "1.2 M oyentes mensuales", 'albumId': "al1", 'album': "Neón Infinito", 'year': 2025, 'tracks': <Map<String, Object>>[
    {'id': "ar1-0", 'title': "Autopista 1986", 'secs': 36},
    {'id': "ar1-1", 'title': "Luces de Neón", 'secs': 34},
    {'id': "ar1-2", 'title': "Corazón de Cromo", 'secs': 38},
    {'id': "ar1-3", 'title': "Medianoche en Tokio", 'secs': 36},
    {'id': "ar1-4", 'title': "Neón Infinito", 'secs': 34},
  ]},
  {'id': "ar2", 'name': "Los Faros del Sur", 'style': "indie", 'listeners': "860 K oyentes mensuales", 'albumId': "al2", 'album': "Kilómetro Cero", 'year': 2024, 'tracks': <Map<String, Object>>[
    {'id': "ar2-0", 'title': "Kilómetro Cero", 'secs': 36},
    {'id': "ar2-1", 'title': "Postales", 'secs': 34},
    {'id': "ar2-2", 'title': "La Última Ronda", 'secs': 38},
    {'id': "ar2-3", 'title': "Ciudad Dormida", 'secs': 36},
    {'id': "ar2-4", 'title': "Faros", 'secs': 34},
  ]},
  {'id': "ar3", 'name': "Marea Lenta", 'style': "lofi", 'listeners': "2.4 M oyentes mensuales", 'albumId': "al3", 'album': "Café a las 3 a. m.", 'year': 2025, 'tracks': <Map<String, Object>>[
    {'id': "ar3-0", 'title': "Café a las 3 a. m.", 'secs': 36},
    {'id': "ar3-1", 'title': "Lluvia en la Ventana", 'secs': 34},
    {'id': "ar3-2", 'title': "Apuntes", 'secs': 38},
    {'id': "ar3-3", 'title': "Tarde de Domingo", 'secs': 36},
    {'id': "ar3-4", 'title': "Persianas", 'secs': 34},
  ]},
  {'id': "ar4", 'name': "Nube Ámbar", 'style': "dream", 'listeners': "540 K oyentes mensuales", 'albumId': "al4", 'album': "Jardines de Vapor", 'year': 2023, 'tracks': <Map<String, Object>>[
    {'id': "ar4-0", 'title': "Jardines de Vapor", 'secs': 36},
    {'id': "ar4-1", 'title': "Flotar", 'secs': 34},
    {'id': "ar4-2", 'title': "Siete Lunas", 'secs': 38},
    {'id': "ar4-3", 'title': "Algodón", 'secs': 36},
    {'id': "ar4-4", 'title': "Despertar Lento", 'secs': 34},
  ]},
  {'id': "ar5", 'name': "Cobalto", 'style': "electro", 'listeners': "1.7 M oyentes mensuales", 'albumId': "al5", 'album': "Frecuencia Azul", 'year': 2026, 'tracks': <Map<String, Object>>[
    {'id': "ar5-0", 'title': "Frecuencia Azul", 'secs': 36},
    {'id': "ar5-1", 'title': "Pulso", 'secs': 34},
    {'id': "ar5-2", 'title': "Circuito", 'secs': 38},
    {'id': "ar5-3", 'title': "Señal", 'secs': 36},
    {'id': "ar5-4", 'title': "Hora Cero", 'secs': 34},
  ]},
  {'id': "ar6", 'name': "Santa Brisa", 'style': "cumbia", 'listeners': "990 K oyentes mensuales", 'albumId': "al6", 'album': "Malecón", 'year': 2025, 'tracks': <Map<String, Object>>[
    {'id': "ar6-0", 'title': "Malecón", 'secs': 36},
    {'id': "ar6-1", 'title': "Brisa de Mar", 'secs': 34},
    {'id': "ar6-2", 'title': "Cumbia del Faro", 'secs': 38},
    {'id': "ar6-3", 'title': "Palmeras", 'secs': 36},
    {'id': "ar6-4", 'title': "Atardecer Dorado", 'secs': 34},
  ]},
];

const demoLiked = <String>["ar1-0", "ar3-1", "ar6-0", "ar4-2", "ar5-0", "ar2-0", "ar3-0", "ar1-3"];

const demoPlaylists = <Map<String, Object>>[
  {'id': "PLprog", 'title': "Para programar", 'desc': "Tú · Enfoque sin letras", 'tracks': <String>["ar5-0", "ar3-0", "ar1-1", "ar5-2", "ar3-2", "ar1-4", "ar5-4", "ar3-4"]},
  {'id': "PLnoche", 'title': "Noches de ciudad", 'desc': "Tú · Para manejar de noche", 'tracks': <String>["ar1-0", "ar2-3", "ar1-2", "ar5-1", "ar2-1", "ar1-3", "ar5-3"]},
  {'id': "PLdomingo", 'title': "Domingo lento", 'desc': "Tú · Café y calma", 'tracks': <String>["ar3-3", "ar4-1", "ar3-1", "ar4-4", "ar3-4", "ar4-0"]},
  {'id': "PLverano", 'title': "Verano en la costa", 'desc': "Tú · Sol, mar y cumbia", 'tracks': <String>["ar6-0", "ar6-1", "ar2-0", "ar6-2", "ar4-3", "ar6-4", "ar2-4"]},
];

const demoMixes = <Map<String, Object>>[
  {'id': "RDmix1", 'title': "Mi mix 1", 'desc': "Luna Arcade, Cobalto, Los Faros del Sur y más", 'tracks': <String>["ar1-1", "ar5-0", "ar2-2", "ar1-4", "ar5-3", "ar2-0", "ar1-2", "ar5-1"]},
  {'id': "RDmix2", 'title': "Mi mix 2", 'desc': "Marea Lenta, Nube Ámbar, Santa Brisa y más", 'tracks': <String>["ar3-0", "ar4-0", "ar6-3", "ar3-2", "ar4-2", "ar6-1", "ar3-4", "ar4-4"]},
  {'id': "RDdesc", 'title': "Descubrimiento semanal", 'desc': "Música nueva para ti, cada lunes", 'tracks': <String>["ar4-3", "ar6-2", "ar2-4", "ar5-4", "ar1-0", "ar3-3", "ar6-4", "ar2-1"]},
];

const demoEssentials = <Map<String, Object>>[
  {'id': "PLes_synth", 'title': "Esencial: Synthwave", 'desc': "Luna Arcade y más", 'style': "synth"},
  {'id': "PLes_indie", 'title': "Esencial: Indie", 'desc': "Los Faros del Sur y más", 'style': "indie"},
  {'id': "PLes_lofi", 'title': "Esencial: Lo-fi", 'desc': "Marea Lenta y más", 'style': "lofi"},
  {'id': "PLes_dream", 'title': "Esencial: Dream pop", 'desc': "Nube Ámbar y más", 'style': "dream"},
  {'id': "PLes_electro", 'title': "Esencial: Electrónica", 'desc': "Cobalto y más", 'style': "electro"},
  {'id': "PLes_cumbia", 'title': "Esencial: Tropical", 'desc': "Santa Brisa y más", 'style': "cumbia"},
];

const demoMoods = <Map<String, Object>>[
  {'title': "Estados de ánimo y momentos", 'items': <Map<String, Object>>[
    {'title': "Concentración", 'params': "mood_focus", 'playlists': <String>["PLprog", "PLes_lofi", "PLes_electro", "RDdesc"]},
    {'title': "Relajación", 'params': "mood_relax", 'playlists': <String>["PLdomingo", "PLes_dream", "PLes_lofi", "RDmix2"]},
    {'title': "Fiesta", 'params': "mood_party", 'playlists': <String>["PLverano", "PLes_cumbia", "PLes_electro", "RDmix1"]},
    {'title': "De noche", 'params': "mood_night", 'playlists': <String>["PLnoche", "PLes_synth", "RDmix1"]},
    {'title': "Para entrenar", 'params': "mood_gym", 'playlists': <String>["PLes_electro", "PLes_indie", "PLnoche"]},
    {'title': "Domingo", 'params': "mood_sunday", 'playlists': <String>["PLdomingo", "PLes_dream", "PLverano"]},
  ]},
  {'title': "Géneros", 'items': <Map<String, Object>>[
    {'title': "Synthwave", 'params': "g_synth", 'playlists': <String>["PLes_synth", "PLnoche", "RDmix1"]},
    {'title': "Indie", 'params': "g_indie", 'playlists': <String>["PLes_indie", "PLverano"]},
    {'title': "Lo-fi", 'params': "g_lofi", 'playlists': <String>["PLes_lofi", "PLdomingo", "PLprog"]},
    {'title': "Dream pop", 'params': "g_dream", 'playlists': <String>["PLes_dream", "PLdomingo"]},
    {'title': "Electrónica", 'params': "g_electro", 'playlists': <String>["PLes_electro", "PLprog"]},
    {'title': "Tropical", 'params': "g_cumbia", 'playlists': <String>["PLes_cumbia", "PLverano"]},
  ]},
];

const demoLyrics = <String, String>{
  "ar2-0": "Dejé la ciudad con el tanque lleno\ny una canción que no sé terminar,\nel mapa doblado sobre el asiento,\nkilómetro cero, volver a empezar.\n\nY si me preguntas a dónde voy\nte digo que no lo sé,\npero el camino sabe quién soy\nmejor que yo lo sé.\n\nKilómetro cero, kilómetro cero,\ntodo lo que dejo, todo lo que quiero.",
  "ar6-0": "Camino por el malecón\ncon la luna de testigo,\nel mar me canta una canción\nque solo baila contigo.\n\nAy, morena de la costa,\nla brisa trae tu nombre,\nla noche es larga y es corta\ncuando la cumbia se esconde.\n\nMalecón, malecón,\nque se mueva el corazón.",
  "ar4-1": "Cierro los ojos y el cuarto se va,\nlas nubes entran por la ventana,\nnada me pesa, nada me ata,\nflotar, flotar.\n\nTu voz es agua, tu risa es sal,\nel tiempo duerme hasta mañana,\nsomos dos hojas en la corriente,\nflotar, flotar.",
  "ar1-1": "Bajo las luces de neón\nla ciudad no tiene final,\ncorre la noche en el motor,\ncorre la sombra en el cristal.\n\nLuces de neón, luces de neón,\npinta de rosa mi corazón,\nochenta y seis, radio y canción,\nluces de neón.",
  "ar2-1": "Te mando postales de lugares\nque nunca vimos juntos,\nla playa gris, los bares,\nla letra con mis asuntos.\n\nPostales sin remitente,\npostales sin dirección,\npara que sepas que siempre\nme llevo tu canción.",
  "ar6-1": "Llega la brisa de mar\ny se lleva la tristeza,\nvamos todos a bailar\nque la noche ya empieza.\n\nBrisa, brisa de mar,\ndale vuelta a la marea,\nque no pare de sonar\nla cumbia de la ribera.",
};
