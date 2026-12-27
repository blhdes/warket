# warket para iPhone: lista de pruebas

🤖 el robot · 📸 el robot hace la foto y Claude la mira · ✋ a mano, en el iPhone

El robot usa una app aparte, «warket pruebas», con bóvedas inventadas: `scripts/device-test/device-test.sh`.
Las casillas no se mueven ni se borran, y las nuevas van al final de su sección.

## 1. Las 12 palabras

- [x] 📸 La primera pantalla se lee bien, con su logo y su título
- [x] 🤖 «Access Vault» está apagado mientras no hay nada escrito
- [x] 🤖 «Generate New Phrase» escribe 12 palabras, distintas cada vez
- [x] 🤖 Con palabras nuevas no se puede entrar hasta marcar «I saved my 12 words»
- [x] 🤖 «Copy Words» copia las 12 palabras, solo en este iPhone y durante 2 minutos, y lo dice
- [x] 🤖 Al cambiar una palabra generada, desaparece el aviso de guardarlas
- [x] 🤖 Con menos de 12 palabras no entra, y dice cuántas hay
- [x] 🤖 Las mismas palabras con mayúsculas y espacios de más abren la misma bóveda
- [x] 🤖 Con «Keep Me Signed In», al cerrar y abrir la app sigue dentro
- [x] 🤖 Sin «Keep Me Signed In», al cerrar y abrir pide las palabras
- [x] 🤖 Quien venía de una versión anterior sigue dentro, y su clave deja de estar en los ajustes
- [x] 🤖 Tras borrar la app e instalarla otra vez, no entra sola con la clave antigua
- [x] 🤖 La primera pantalla no se mueve si cabe entera

## 2. Listas

- [x] 🤖 Una bóveda vacía dice que aún no hay listas y cómo crear una
- [x] 🤖 Se crea una lista con nombre y etiquetas, y aparece al final
- [x] 🤖 Sin nombre no se puede guardar
- [x] 🤖 Una etiqueta escrita sin pulsar «Add» también se guarda
- [x] 🤖 Las etiquetas se guardan en minúsculas, sin repetir, y se pueden quitar
- [x] 🤖 Se edita el nombre de una lista
- [x] 🤖 Al borrar pregunta antes, dice cuántos activos se van, y con «Cancel» no se borra
- [x] 🤖 Al confirmar, se borran la lista y sus activos
- [x] 🤖 Se cambia el orden arrastrando, y sigue igual al cerrar y abrir
- [x] 🤖 Se cambia de lista a cuadrícula, y se queda así al cerrar y abrir
- [x] 🤖 En la cuadrícula, al mantener pulsado se puede editar y borrar
- [x] 🤖 El número de activos de cada lista es el correcto, también al volver tras añadir uno
- [x] 🤖 La búsqueda encuentra listas por su nombre, y por el nombre o el ticker de sus activos
- [x] 🤖 El filtro por etiqueta deja solo las listas que la tienen
- [x] 🤖 Si no hay resultados lo dice, y «Show All» quita la búsqueda y el filtro
- [x] 🤖 Al volver a la app aparece lo que se cambió desde la web, sin círculo de carga ni gesto de recargar, y sin conexión se queda lo que había
- [x] 📸 La lista y la cuadrícula se ven bien, también con nombres largos
- [x] 🤖 Con cambios sin guardar, la hoja de una lista no se cierra al bajarla, y lo escrito sigue ahí
- [x] 🤖 Con un filtro puesto su botón se tiñe, en las listas y en los activos
- [x] 🤖 Con cambios sin guardar, la ✕ de la hoja de una lista pregunta antes de perderlos

## 3. Activos

- [x] 🤖 Una lista vacía dice que aún no hay activos y cómo añadir uno
- [x] 🤖 Se crea un activo con todos sus campos
- [x] 🤖 Se crea un activo solo con el nombre, y sin nombre no se puede guardar
- [x] 🤖 El ticker se guarda en mayúsculas
- [x] 🤖 El resumen no pasa de 250 caracteres, y el contador lo dice
- [x] 🤖 Las notas se escriben con su formato a la vista: «# Plan» se ve como título, sin su «#»
- [x] 🤖 «Fetch Title» trae el título de una página, también de las hechas con scripts
- [x] 🤖 Algo que no es una web no se puede añadir como enlace
- [x] 🤖 Se quita un enlace en el editor
- [x] 🤖 Se edita un activo desde su ficha, y la ficha y la lista enseñan lo nuevo
- [x] 🤖 Se borra un activo desde la lista, preguntando antes
- [x] 🤖 Se borra un activo desde su ficha, y vuelve a la lista
- [x] 🤖 Se cambia el orden arrastrando, y se guarda
- [x] 🤖 La búsqueda encuentra por nombre, ticker y resumen
- [x] 🤖 El filtro por etiqueta deja solo los activos que la tienen
- [x] 🤖 Con cambios sin guardar, la hoja de un activo no se cierra al bajarla, y lo escrito sigue ahí
- [x] 📸 La ficha completa se ve bien: imagen, notas con formato, etiquetas y enlaces
- [x] 📸 El editor de activos se ve bien
- [x] 🤖 Con cambios sin guardar, la ✕ de la hoja de un activo pregunta antes de perderlos
- [x] 🤖 Al añadir un enlace, el icono de su web se queda a su lado en la lista del editor
- [x] 🤖 La barra sobre el teclado da título, negrita, cursiva y listas a las notas, y todo se guarda
- [x] 🤖 El enlace de las notas pide la dirección, y no acepta lo que no es una web
- [x] 🤖 En una lista de las notas, Intro sigue la lista, y en una línea vacía la termina
- [x] 🤖 Unas notas que no se tocan se guardan igual, y las que llevan una tabla se editan como Markdown
- [x] 📸 Las notas y su barra se ven bien al escribir, en claro y en oscuro
- [x] 🤖 Al tocar un enlace dentro de las notas que se editan, no se abre
- [x] 🤖 Con el dedo sobre las notas, la hoja también sube y baja
- [x] 🤖 Con el teclado abierto, la línea que se escribe queda por encima de la barra
- [x] 🤖 En la ficha, un punto largo de una lista se lee entero, sin «…»

## 4. Enlaces

- [x] 🤖 Un enlace de la ficha abre su web
- [x] 🤖 Un enlace que no es una web no se abre, y dice por qué
- [x] 🤖 «Copy Link» copia la dirección
- [x] 🤖 «Share» comparte la dirección
- [x] 🤖 Un enlace dentro de las notas abre su web

## 5. Compartir en solo lectura

- [x] 🤖 «Share Read-Only Key» copia la clave de la bóveda, y lo dice
- [x] 🤖 Con la clave de otra persona se ve su bóveda
- [x] 🤖 En una bóveda ajena no hay nada para crear, editar, ordenar ni borrar
- [x] 🤖 Una clave mal escrita, o que no existe, da un error claro
- [x] 🤖 «Exit Shared Vault» vuelve a la primera pantalla
- [x] 🤖 Al cerrar y abrir, la bóveda ajena no se queda abierta

## 6. Exportar e importar

- [x] 🤖 Se exporta la bóveda entera, con la fecha en el nombre del archivo
- [x] 🤖 Al importar, las listas nuevas se añaden, y dice cuántas
- [x] 🤖 Al importar una lista que ya existe, sus activos se juntan con los que había
- [x] 🤖 Un archivo que no es de warket, o con un activo sin nombre, da un error claro y no cambia nada
- [x] 🤖 Lo exportado se puede importar en una bóveda vacía, y queda igual
- [x] ✋ Se exporta y se importa con la app Archivos de verdad (su ventana es de iOS)

## 7. Bloquear, borrar y About

- [x] 🤖 «Lock Vault» pregunta antes, y con «Cancel» sigue dentro
- [x] 🤖 Al bloquear vuelve a la primera pantalla, y la clave ya no está guardada
- [x] 🤖 «Delete Vault» pregunta dos veces, y con «Cancel» no se borra nada
- [x] 🤖 Al confirmar se borra todo y vuelve a la primera pantalla
- [x] 🤖 Las mismas palabras abren después una bóveda vacía
- [x] 🤖 About enseña la versión y abre la privacidad y el soporte

## 8. Sin conexión y errores

- [x] 🤖 Sin conexión, Listas lo dice, y «Try Again» funciona cuando vuelve
- [x] 🤖 Sin conexión, Activos lo dice, y «Try Again» funciona cuando vuelve
- [x] 🤖 Si falla al guardar, avisa y no se pierde lo escrito
- [x] 🤖 Si falla al borrar, avisa y no se borra nada
- [x] 🤖 Si falla al ordenar, avisa y vuelve el orden de antes
- [x] 🤖 Si falla al borrar la bóveda, avisa y sigue dentro
- [x] 🤖 Con una conexión lenta, Listas y Activos enseñan la forma de lo que viene, sin círculos de carga
- [x] 🤖 Con una conexión lenta, abrir una bóveda ajena y borrar la propia lo dicen con palabras, y no se puede pulsar dos veces

## 9. Aspecto

- [x] 📸 Todo se lee en modo claro
- [x] 📸 Todo se lee en modo oscuro
- [x] 📸 Con texto grande no se corta nada importante
- [x] 📸 Con el texto más grande de todos se puede usar
- [x] 🤖 Todos los botones tienen nombre para VoiceOver
- [x] 📸 Las formas grises de la carga se parecen a lo que llega después, en claro y en oscuro

## 10. A mano

- [x] ✋ Al instalar encima de la versión que hay, sigue dentro (solo se puede probar una vez)
- [x] ✋ La misma bóveda nueva se ve igual en el iPhone y en la web (servidor de verdad)
- [x] ✋ Un enlace se comparte con otra app (su menú es de iOS)
- [x] ✋ El icono se ve bien en claro, oscuro, teñido y transparente
- [x] ✋ Las vibraciones se notan bien, y al ordenar no vibra dos veces
- [x] 🤖 Con VoiceOver se puede crear una lista y un activo de oído
- [x] 📸 Con más contraste, menos transparencia y menos movimiento, todo se lee
- [x] ✋ Con enlaces de verdad (una noticia, X y Reddit), se guardan con su título
- [x] ✋ Con la negrita de iOS, todo se lee

## 11. El título de los enlaces

- [x] 🤖 Al añadir un enlace sin escribir título, se guarda con el de la página, sin tocar la flecha
- [x] 🤖 El título aparece solo al terminar de escribir la dirección
- [x] 🤖 Un título escrito a mano no se cambia
- [x] 🤖 Si se cambia la dirección, el título es el de la página nueva
- [x] 🤖 Un título con apóstrofo o con símbolos se guarda entero
- [x] 🤖 Si la página no da título, se guarda con su dirección
- [x] 🤖 Un nombre que no dice nada («Reddit», «Just a moment...») no se usa como título
- [x] 🤖 Con una conexión lenta «Add» espera al título, con una línea gris en su sitio
- [x] 🤖 Al cerrar mientras espera, no se añade nada
- [x] 🤖 Sin conexión el enlace se añade igual, con su dirección
- [x] 🤖 La ficha enseña el título, con la dirección debajo
- [x] 🤖 Un enlace de X o de Reddit toma lo que dice la publicación, también si es un enlace corto
- [x] 🤖 Una página que solo enseña su título al abrirla de verdad también lo da
- [x] 🤖 Un PDF se guarda con el título que lleva dentro o, si no tiene uno bueno, con el nombre del archivo
- [x] 🤖 Un título largo ocupa dos líneas en la ficha, en vez de cortarse en una
