# Catálogo ficticio de la demo web. Todo es inventado: artistas, títulos,
# letras, portadas (generativas) y música (sintetizada por synth.py).
ARTISTS = [
 ('ar1','Luna Arcade','synth','1.2 M oyentes mensuales','al1','Neón Infinito',2025,
  ['Autopista 1986','Luces de Neón','Corazón de Cromo','Medianoche en Tokio','Neón Infinito'],'#ff2d95','#2b0f54'),
 ('ar2','Los Faros del Sur','indie','860 K oyentes mensuales','al2','Kilómetro Cero',2024,
  ['Kilómetro Cero','Postales','La Última Ronda','Ciudad Dormida','Faros'],'#f2a541','#1c3144'),
 ('ar3','Marea Lenta','lofi','2.4 M oyentes mensuales','al3','Café a las 3 a. m.',2025,
  ['Café a las 3 a. m.','Lluvia en la Ventana','Apuntes','Tarde de Domingo','Persianas'],'#c9ada7','#22223b'),
 ('ar4','Nube Ámbar','dream','540 K oyentes mensuales','al4','Jardines de Vapor',2023,
  ['Jardines de Vapor','Flotar','Siete Lunas','Algodón','Despertar Lento'],'#ffb4a2','#6d597a'),
 ('ar5','Cobalto','electro','1.7 M oyentes mensuales','al5','Frecuencia Azul',2026,
  ['Frecuencia Azul','Pulso','Circuito','Señal','Hora Cero'],'#00e5ff','#03045e'),
 ('ar6','Santa Brisa','cumbia','990 K oyentes mensuales','al6','Malecón',2025,
  ['Malecón','Brisa de Mar','Cumbia del Faro','Palmeras','Atardecer Dorado'],'#ffd166','#ef476f'),
]
STYLE_KEYS = {
 'synth':  [('A','min',96),('D','min',100),('F#','min',92),('C','min',104),('E','min',98)],
 'indie':  [('E','min',112),('G','maj',120),('C','maj',108),('A','min',100),('D','maj',116)],
 'lofi':   [('D','maj',74),('B','min',80),('F','maj',72),('A','min',78),('E','maj',76)],
 'dream':  [('F','maj',90),('A','maj',84),('C#','min',88),('D','maj',82),('B','maj',86)],
 'electro':[('C','min',122),('F#','min',126),('A','min',124),('G','min',120),('D#','min',128)],
 'cumbia': [('G','maj',94),('E','maj',96),('A','min',92),('C','maj',98),('D','maj',95)],
}
PROGS = {'min':[[0,5,2,6],[0,3,5,4],[0,6,5,6],[0,5,3,4],[0,6,3,4]],
         'maj':[[0,4,5,3],[0,5,3,4],[0,3,4,4],[0,2,3,4],[0,4,3,4]]}
SECS = [36,34,38,36,34]
LIKED = ['ar1-0','ar3-1','ar6-0','ar4-2','ar5-0','ar2-0','ar3-0','ar1-3']
PLAYLISTS = [
 ('PLprog','Para programar','Tú · Enfoque sin letras',['ar5-0','ar3-0','ar1-1','ar5-2','ar3-2','ar1-4','ar5-4','ar3-4'],'#4cc9f0','#3a0ca3'),
 ('PLnoche','Noches de ciudad','Tú · Para manejar de noche',['ar1-0','ar2-3','ar1-2','ar5-1','ar2-1','ar1-3','ar5-3'],'#f72585','#10002b'),
 ('PLdomingo','Domingo lento','Tú · Café y calma',['ar3-3','ar4-1','ar3-1','ar4-4','ar3-4','ar4-0'],'#e9c46a','#264653'),
 ('PLverano','Verano en la costa','Tú · Sol, mar y cumbia',['ar6-0','ar6-1','ar2-0','ar6-2','ar4-3','ar6-4','ar2-4'],'#06d6a0','#ef476f'),
]
MIXES = [
 ('RDmix1','Mi mix 1','Luna Arcade, Cobalto, Los Faros del Sur y más',['ar1-1','ar5-0','ar2-2','ar1-4','ar5-3','ar2-0','ar1-2','ar5-1'],'#7209b7','#f72585'),
 ('RDmix2','Mi mix 2','Marea Lenta, Nube Ámbar, Santa Brisa y más',['ar3-0','ar4-0','ar6-3','ar3-2','ar4-2','ar6-1','ar3-4','ar4-4'],'#2a9d8f','#e9c46a'),
 ('RDdesc','Descubrimiento semanal','Música nueva para ti, cada lunes',['ar4-3','ar6-2','ar2-4','ar5-4','ar1-0','ar3-3','ar6-4','ar2-1'],'#ff9f1c','#2ec4b6'),
]
ESSENTIALS = [
 ('PLes_synth','Esencial: Synthwave','Luna Arcade y más','synth'),
 ('PLes_indie','Esencial: Indie','Los Faros del Sur y más','indie'),
 ('PLes_lofi','Esencial: Lo-fi','Marea Lenta y más','lofi'),
 ('PLes_dream','Esencial: Dream pop','Nube Ámbar y más','dream'),
 ('PLes_electro','Esencial: Electrónica','Cobalto y más','electro'),
 ('PLes_cumbia','Esencial: Tropical','Santa Brisa y más','cumbia'),
]
MOODS = [
 ('Estados de ánimo y momentos', [
   ('Concentración','mood_focus',['PLprog','PLes_lofi','PLes_electro','RDdesc']),
   ('Relajación','mood_relax',['PLdomingo','PLes_dream','PLes_lofi','RDmix2']),
   ('Fiesta','mood_party',['PLverano','PLes_cumbia','PLes_electro','RDmix1']),
   ('De noche','mood_night',['PLnoche','PLes_synth','RDmix1']),
   ('Para entrenar','mood_gym',['PLes_electro','PLes_indie','PLnoche']),
   ('Domingo','mood_sunday',['PLdomingo','PLes_dream','PLverano']),
 ]),
 ('Géneros', [
   ('Synthwave','g_synth',['PLes_synth','PLnoche','RDmix1']),
   ('Indie','g_indie',['PLes_indie','PLverano']),
   ('Lo-fi','g_lofi',['PLes_lofi','PLdomingo','PLprog']),
   ('Dream pop','g_dream',['PLes_dream','PLdomingo']),
   ('Electrónica','g_electro',['PLes_electro','PLprog']),
   ('Tropical','g_cumbia',['PLes_cumbia','PLverano']),
 ]),
]
LYRICS = {
 'ar2-0': "Dejé la ciudad con el tanque lleno\ny una canción que no sé terminar,\nel mapa doblado sobre el asiento,\nkilómetro cero, volver a empezar.\n\nY si me preguntas a dónde voy\nte digo que no lo sé,\npero el camino sabe quién soy\nmejor que yo lo sé.\n\nKilómetro cero, kilómetro cero,\ntodo lo que dejo, todo lo que quiero.",
 'ar6-0': "Camino por el malecón\ncon la luna de testigo,\nel mar me canta una canción\nque solo baila contigo.\n\nAy, morena de la costa,\nla brisa trae tu nombre,\nla noche es larga y es corta\ncuando la cumbia se esconde.\n\nMalecón, malecón,\nque se mueva el corazón.",
 'ar4-1': "Cierro los ojos y el cuarto se va,\nlas nubes entran por la ventana,\nnada me pesa, nada me ata,\nflotar, flotar.\n\nTu voz es agua, tu risa es sal,\nel tiempo duerme hasta mañana,\nsomos dos hojas en la corriente,\nflotar, flotar.",
 'ar1-1': "Bajo las luces de neón\nla ciudad no tiene final,\ncorre la noche en el motor,\ncorre la sombra en el cristal.\n\nLuces de neón, luces de neón,\npinta de rosa mi corazón,\nochenta y seis, radio y canción,\nluces de neón.",
 'ar2-1': "Te mando postales de lugares\nque nunca vimos juntos,\nla playa gris, los bares,\nla letra con mis asuntos.\n\nPostales sin remitente,\npostales sin dirección,\npara que sepas que siempre\nme llevo tu canción.",
 'ar6-1': "Llega la brisa de mar\ny se lleva la tristeza,\nvamos todos a bailar\nque la noche ya empieza.\n\nBrisa, brisa de mar,\ndale vuelta a la marea,\nque no pare de sonar\nla cumbia de la ribera.",
}
