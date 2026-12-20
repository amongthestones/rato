"""Writes the string catalogs. Add a line here for every new text, then run: python3 tools/strings.py"""
import json

ES = {
    # Trackpad
    "Trackpad": "Trackpad",
    "Moving": "Moviendo",
    "Scrolling": "Desplazando",
    "Gesture": "Gesto",
    "Click": "Clic",
    "Right click": "Clic derecho",
    "Dragging": "Arrastrando",
    "Show or hide the iPad's keyboard": "Mostrar u ocultar el teclado del iPad",
    "Media controls": "Controles multimedia",
    "Settings": "Ajustes",
    "Previous track": "Pista anterior",
    "Play or pause": "Reproducir o pausar",
    "Next track": "Pista siguiente",
    "Mute": "Silenciar",
    "Volume down": "Bajar el volumen",
    "Volume up": "Subir el volumen",
    # Connection
    "Connect your iPad": "Conecta tu iPad",
    "Keep it nearby and unlocked.": "Tenlo cerca y desbloqueado.",
    "Choose your iPad": "Elegir mi iPad",
    "Looking for %@": "Buscando %@",
    "Keep your iPad nearby and unlocked.": "Ten el iPad cerca y desbloqueado.",
    "Choose another iPad": "Elegir otro iPad",
    "Connecting to %@": "Conectando con %@",
    "If your iPad asks to pair, tap Pair.": "Si el iPad te pide enlazar, toca Enlazar.",
    "Cancel": "Cancelar",
    "Disconnected": "Desconectado",
    "Your iPad can use its own keyboard again.": "El iPad ya puede volver a usar su teclado.",
    "Connect again": "Volver a conectar",
    "Bluetooth is off": "El Bluetooth está desactivado",
    "Turn it on in Control Center.": "Actívalo en el centro de control.",
    "Rato can't use Bluetooth": "Rato no puede usar el Bluetooth",
    "Allow Bluetooth for Rato in Settings.": "Permite que Rato use el Bluetooth en Ajustes.",
    "Open Settings": "Abrir Ajustes",
    "No Bluetooth here": "Aquí no hay Bluetooth",
    "Rato needs a real iPhone. It can't connect from the Simulator.": "Rato necesita un iPhone de verdad. No puede conectarse desde el simulador.",
    "Rato couldn't start": "Rato no ha podido iniciarse",
    "Try again": "Reintentar",
    # Settings
    "Done": "OK",
    "Connected": "Conectado",
    "Disconnect": "Desconectar",
    "Your iPad hides its keyboard while Rato is connected. To bring it back, tap the keyboard button above the trackpad.": "El iPad oculta su teclado mientras Rato está conectado. Para recuperarlo, toca el botón del teclado que hay encima del trackpad.",
    "Your iPad": "Tu iPad",
    "Looking for your iPad": "Buscando tu iPad",
    "Can't find your iPad?": "¿No encuentras tu iPad?",
    "Click buttons": "Botones de clic",
    "Left and right, along the bottom": "Izquierdo y derecho, en la parte de abajo",
    "Hold to drag": "Mantener para arrastrar",
    "Rest a finger, then move it": "Deja un dedo quieto y luego muévelo",
    "Pointer speed": "Velocidad del puntero",
    "On your iPad": "En tu iPad",
    "On your iPad, open Settings > General > Trackpad. You can change the scrolling direction there too.": "En el iPad, abre Ajustes > General > Trackpad. Ahí también puedes cambiar la dirección del desplazamiento.",
    "Forget This iPad": "Olvidar este iPad",
    "On your iPad, go to Settings > Bluetooth and forget this iPhone too.": "En el iPad, ve a Ajustes > Bluetooth y olvida también este iPhone.",
    "Try this": "Prueba esto",
    "Unlock your iPad and keep it close.": "Desbloquea el iPad y tenlo cerca.",
    "Check that Bluetooth is on.": "Comprueba que el Bluetooth está activado.",
    "Install Rato on your iPad too, open it and tap Pair with iPhone.": "Instala Rato también en el iPad, ábrelo y toca Enlazar con el iPhone.",
    "Other devices nearby": "Otros dispositivos cercanos",
    "If you gave your iPad its own name, it may be in this list.": "Si le pusiste otro nombre a tu iPad, puede que esté en esta lista.",
    # Gestures
    "Gestures": "Gestos",
    "Tap with one finger.": "Toca con un dedo.",
    "Tap with two fingers.": "Toca con dos dedos.",
    "Drag": "Arrastrar",
    "Rest a finger until you feel a click, then move it.": "Deja un dedo quieto hasta que notes un clic y luego muévelo.",
    "Scroll": "Desplazarse",
    "Slide two fingers.": "Desliza dos dedos.",
    "Zoom": "Zoom",
    "Pinch with two fingers.": "Pellizca con dos dedos.",
    "Go Home": "Ir a la pantalla de inicio",
    "Swipe up with three fingers.": "Desliza tres dedos hacia arriba.",
    "See open apps": "Ver las apps abiertas",
    "Swipe up with three fingers and hold.": "Desliza tres dedos hacia arriba y no los levantes.",
    "Switch apps": "Cambiar de app",
    "Swipe left or right with three fingers.": "Desliza tres dedos a la izquierda o a la derecha.",
    # iPad
    "Open Rato on your iPhone and keep it next to this iPad.": "Abre Rato en el iPhone y tenlo al lado de este iPad.",
    "Pair with iPhone": "Enlazar con el iPhone",
    "Connect": "Conectar",
    "You only do this once. After that, just open Rato on your iPhone. You don't need to open it here again.": "Solo tienes que hacerlo una vez. Después basta con abrir Rato en el iPhone. Aquí no hace falta volver a abrirlo.",
    "Pointer": "Puntero",
    "Working": "Funciona",
    "Move a finger on your iPhone": "Mueve un dedo en el iPhone",
    "Click here": "Haz clic aquí",
    "Not yet": "Todavía no",
    "Try it": "Pruébalo",
    "Change the pointer speed in Settings > General > Trackpad. You'll see that page while your iPhone is connected.": "Cambia la velocidad del puntero en Ajustes > General > Trackpad. Verás esa página mientras el iPhone esté conectado.",
    "Looking for your iPhone": "Buscando tu iPhone",
    "If you're asked to pair, tap Pair on both devices": "Si te pide enlazar, toca Enlazar en los dos dispositivos",
    "Connected. Move a finger on your iPhone to see the pointer.": "Conectado. Mueve un dedo en el iPhone para ver el puntero.",
    "No iPhone found. Open Rato on the iPhone, keep it next to the iPad, and try again.": "No se ha encontrado ningún iPhone. Abre Rato en el iPhone, acércalo al iPad e inténtalo de nuevo.",
    "Bluetooth is off. Turn it on in Control Center and try again.": "El Bluetooth está desactivado. Actívalo en el centro de control e inténtalo de nuevo.",
    "Rato can't use Bluetooth. Allow it in Settings > Apps > Rato.": "Rato no puede usar el Bluetooth. Permítelo en Ajustes > Apps > Rato.",
    "This device has no Bluetooth that Rato can use.": "Este dispositivo no tiene un Bluetooth que Rato pueda usar.",
    "The iPhone didn't answer. Close Rato on the iPhone, open it again, and try again.": "El iPhone no ha respondido. Cierra Rato en el iPhone, vuelve a abrirlo e inténtalo de nuevo.",
    "The connection dropped. Try again.": "Se ha cortado la conexión. Inténtalo de nuevo.",
    "The iPad sees the iPhone but not Rato. Close Rato on the iPhone, open it again, and try again.": "El iPad ve el iPhone, pero no Rato. Cierra Rato en el iPhone, vuelve a abrirlo e inténtalo de nuevo.",
    "Pairing didn't finish. In Settings > Bluetooth, forget this iPhone if it's listed, then try again.": "El enlace no se ha completado. En Ajustes > Bluetooth, olvida este iPhone si aparece e inténtalo de nuevo.",
}
BLUETOOTH = ("Rato uses Bluetooth so your iPhone can act as a trackpad for your iPad.",
             "Rato usa el Bluetooth para que tu iPhone funcione como trackpad de tu iPad.")


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def write(name, strings):
    with open(f"Sources/{name}.xcstrings", "w") as f:
        json.dump({"sourceLanguage": "en", "strings": strings, "version": "1.0"}, f,
                  ensure_ascii=False, indent=2, sort_keys=True)


if __name__ == "__main__":
    write("Localizable", {k: {"extractionState": "manual", "localizations": {"es": unit(v)}} for k, v in ES.items()})
    write("InfoPlist", {"NSBluetoothAlwaysUsageDescription": {
        "localizations": {"en": unit(BLUETOOTH[0]), "es": unit(BLUETOOTH[1])}}})
