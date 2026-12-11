// Ajoute au fichier extras.json les traductions de la page « Bug ou avis ».
const fs = require('fs');
const f = __dirname + '/extras.json';
const ex = JSON.parse(fs.readFileSync(f, 'utf8'));
Object.assign(ex, {
  'Bug ou avis': ['Bug or feedback', 'Fehler oder Feedback', 'Bug o commenti', 'Errur u avis'],
  'Un bug ? Un avis ?': ['A bug? Some feedback?', 'Ein Fehler? Ein Feedback?', 'Un bug? Un commento?', 'Ina errur? In avis?'],
  'Un bug': ['A bug', 'Ein Fehler', 'Un bug', 'Ina errur'],
  'Une idée ou une suggestion': ['An idea or a suggestion', 'Eine Idee oder ein Vorschlag', 'Un’idea o un suggerimento', 'Ina idea u ina proposta'],
  'Un texte à corriger ou à traduire': ['A text to correct or translate', 'Ein Text zum Korrigieren oder Übersetzen', 'Un testo da correggere o tradurre', 'In text da correger u da translatar'],
  'Autre chose': ['Something else', 'Etwas anderes', 'Altro', 'Insatge auter'],
  'Merci, votre message est envoyé.': ['Thank you, your message has been sent.', 'Danke, Ihre Nachricht wurde gesendet.', 'Grazie, il suo messaggio è stato inviato.', 'Grazia fitg, Voss messadi è vegnì tramess.'],
  'Envoyer un autre message': ['Send another message', 'Weitere Nachricht senden', 'Invia un altro messaggio', 'Trametter in auter messadi'],
  'CareWatch™ est en alpha fermée. Vos retours nous aident à l’améliorer. Un bug, une idée ou une faute dans un texte, tout nous intéresse.': [
    'CareWatch™ is in closed alpha. Your feedback helps us improve it. A bug, an idea or a mistake in a text, everything interests us.',
    'CareWatch™ befindet sich in einer geschlossenen Alpha-Phase. Ihre Rückmeldungen helfen uns, die Website zu verbessern. Ob Fehler, Idee oder Tippfehler in einem Text, alles interessiert uns.',
    'CareWatch™ è in alfa chiusa. I suoi commenti ci aiutano a migliorarlo. Un bug, un’idea o un errore in un testo, tutto ci interessa.',
    'CareWatch™ è en alfa serrada. Vossas responsas ans gidan da meglierar il site. In’errur, ina idea u in sbagl en in text, tut ans interessescha.'],
  'Ce formulaire sert aux retours sur le site. Pour raconter une expérience de soins, utilisez Témoigner. Évitez d’y écrire des noms de personnes ou des données de santé.': [
    'This form is for feedback on the site. To tell us about an experience of care, use Share your experience. Avoid writing names of people or health data here.',
    'Dieses Formular dient Rückmeldungen zur Website. Um eine Erfahrung mit der Versorgung zu schildern, nutzen Sie «Erfahrung teilen». Bitte schreiben Sie hier keine Namen von Personen oder Gesundheitsdaten.',
    'Questo modulo serve per i commenti sul sito. Per raccontare un’esperienza di cura, usi «Testimoniare». Eviti di scrivere qui nomi di persone o dati sanitari.',
    'Quest formular serva per las responsas davart il site. Per raquintar ina experientga da tgira, duvrai «Dar perditga». Evitai d’scriver qua nums da persunas u datas da sanadad.'],
  'Votre retour concerne': ['Your feedback is about', 'Ihre Rückmeldung betrifft', 'Il suo commento riguarda', 'Voss avis pertutga'],
  'Votre message': ['Your message', 'Ihre Nachricht', 'Il suo messaggio', 'Voss messadi'],
  'Décrivez ce que vous avez vu ou ce que vous proposez.': ['Describe what you saw or what you suggest.', 'Beschreiben Sie, was Sie gesehen haben oder was Sie vorschlagen.', 'Descriva ciò che ha visto o ciò che propone.', 'Descrivai tge che Vus avais vis u tge che Vus propuni.'],
  'Page concernée': ['Page concerned', 'Betroffene Seite', 'Pagina interessata', 'Pagina pertutgada'],
  'Votre e-mail (facultatif)': ['Your e-mail (optional)', 'Ihre E-Mail-Adresse (freiwillig)', 'La sua e-mail (facoltativa)', 'Voss e-mail (facultativ)'],
  'Seulement si vous souhaitez une réponse.': ['Only if you would like a reply.', 'Nur, wenn Sie eine Antwort wünschen.', 'Solo se desidera una risposta.', 'Be sche Vus giavuschais ina resposta.'],
  'Joindre les informations techniques : version, langue, navigateur et taille d’écran.': ['Attach technical information: version, language, browser and screen size.', 'Technische Angaben beifügen: Version, Sprache, Browser und Bildschirmgrösse.', 'Allegare le informazioni tecniche: versione, lingua, browser e dimensione dello schermo.', 'Agiuntar las infurmaziuns tecnicas: versiun, lingua, navigatur e grondezza da la visur.'],
  'Écrivez au moins 10 caractères.': ['Write at least 10 characters.', 'Schreiben Sie mindestens 10 Zeichen.', 'Scriva almeno 10 caratteri.', 'Scrivai almain 10 segns.'],
  'Cette adresse e-mail n’est pas valide.': ['This e-mail address is not valid.', 'Diese E-Mail-Adresse ist ungültig.', 'Questo indirizzo e-mail non è valido.', 'Questa adressa dad e-mail n’è betg valida.'],
  'Le message n’a pas pu être envoyé. Écrivez-nous à': ['The message could not be sent. Write to us at', 'Die Nachricht konnte nicht gesendet werden. Schreiben Sie uns an', 'Il messaggio non ha potuto essere inviato. Ci scriva a', 'Il messadi n’è betg pudì vegnir tramess. Scrivai a nus a'],
  'Envoi…': ['Sending…', 'Wird gesendet…', 'Invio…', 'Trametter…'],
});
fs.writeFileSync(f, JSON.stringify(ex, null, 1));
console.log(Object.keys(ex).length + ' extras');
