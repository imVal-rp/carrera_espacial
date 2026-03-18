import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  // --- VARIABLES DE FÍSICA Y MOVIMIENTO ---
  double naveX = 0;
  double naveY = 0;
  double screenWidth = 0;
  double screenHeight = 0;

  // Variables para suavizar el movimiento
  double velocidadNave = 0;
  double friccion = 0.85; // Cuánto frena la nave por sí sola
  double sensibilidadSensor = -0.6; // Valor original era -5. Reducido drasticamente.

  // --- VARIABLES DEL JUEGO ---
  List<Offset> meteoritos = [];
  Timer? gameTimer;
  StreamSubscription<AccelerometerEvent>? sensorSubscription;
  bool juegoActivo = true;
  int puntuacion = 0;

  // --- TAMAÑOS PARA HITBOXES ---
  final double naveSize = 50.0;
  final double meteoritoSize = 40.0;

  @override
  void initState() {
    super.initState();
    iniciarJuego();
  }

  void iniciarJuego() {
    setState(() {
      juegoActivo = true;
      meteoritos.clear();
      puntuacion = 0;
      velocidadNave = 0;
    });

    // 1. ESCUCHAR EL ACELERÓMETRO (Para calcular la velocidad objetivo, no la posición)
    sensorSubscription = accelerometerEventStream().listen((AccelerometerEvent event) {
      if (!juegoActivo) return;
      
      // En lugar de mover X directamente, acumulamos velocidad basada en la inclinación
      // Multiplicado por la sensibilidad reducida
      velocidadNave += event.x * sensibilidadSensor;
    });

    // 2. BUCLE PRINCIPAL DEL JUEGO (Actualizado para más fluidez, ~60 FPS)
    // Reducimos el retraso de 30ms a 16ms para una actualización más rápida y fluida
    gameTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!juegoActivo) return;

      setState(() {
        // --- SUAVIZADO DE MOVIMIENTO (FÍSICA BÁSICA) ---
        // Aplicamos fricción para que la nave no se mueva para siempre
        velocidadNave *= friccion;
        
        // Actualizamos la posición real basada en la velocidad
        naveX += velocidadNave;

        // Limitar los bordes con precisión
        if (naveX < 0) {
          naveX = 0;
          velocidadNave = 0; // Detener la velocidad al chocar pared
        }
        if (naveX > screenWidth - naveSize) {
          naveX = screenWidth - naveSize;
          velocidadNave = 0; // Detener la velocidad al chocar pared
        }

        // --- LÓGICA DE METEORITOS (Sin cambios) ---
        // Generar meteoritos aleatoriamente (menos frecuente porque el loop es más rápido)
        if (Random().nextInt(60) == 1) { // Aumentado el rango de 20 a 60
          meteoritos.add(Offset(Random().nextDouble() * (screenWidth - meteoritoSize), -meteoritoSize));
        }

        // Mover meteoritos hacia abajo y limpiar los que salen
        List<Offset> nuevosMeteoritos = [];
        for (var m in meteoritos) {
          // Ajustar velocidad de caída para el nuevo frame-rate
          double nuevaY = m.dy + 5; 
          
          if (nuevaY < screenHeight) {
            nuevosMeteoritos.add(Offset(m.dx, nuevaY));
            
            // --- VERIFICAR COLISIÓN PRECISA ---
            if (hayColisionPrecisa(naveX, naveY, m.dx, nuevaY)) {
              finalizarJuego();
            }
          } else {
            puntuacion++; // Suma puntos si esquivas
          }
        }
        meteoritos = nuevosMeteoritos;
      });
    });
  }

  // --- NUEVA FUNCIÓN DE COLISIÓN PRECISA ---
  bool hayColisionPrecisa(double nx, double ny, double mx, double my) {
    // Definimos márgenes internos de "seguridad" para los hitboxes.
    // Esto hace que el área de colisión real sea más pequeña que la imagen visible.
    // Ajusta estos valores si sientes que sigue siendo injusto o muy permisivo.
    final double margenNave = 8.0; 
    final double margenMeteorito = 4.0;

    // Rectángulos reducidos que ignoran los bordes transparentes de tus sprites.
    Rect rectNave = Rect.fromLTWH(
        nx + margenNave, // Mover el borde izquierdo hacia adentro
        ny + margenNave, // Mover el borde superior hacia adentro
        naveSize - (margenNave * 2), // Reducir el ancho total
        naveSize - (margenNave * 2)  // Reducir el alto total
    );
    
    Rect rectMeteorito = Rect.fromLTWH(
        mx + margenMeteorito,
        my + margenMeteorito,
        meteoritoSize - (margenMeteorito * 2),
        meteoritoSize - (margenMeteorito * 2)
    );

    return rectNave.overlaps(rectMeteorito);
  }

  void finalizarJuego() {
    setState(() {
      juegoActivo = false;
      gameTimer?.cancel();
      sensorSubscription?.cancel(); // Cancelar suscripción del sensor
    });
    
    // Mostrar mensaje de derrota (igual que antes)
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text("¡Game Over!"),
        content: Text("Esquivaste $puntuacion meteoritos."),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              resetearJuego();
            },
            child: const Text("Reintentar"),
          )
        ],
      ),
    );
  }

  void resetearJuego() {
    // El reset se maneja ahora completamente al inicio de iniciarJuego()
    iniciarJuego();
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    sensorSubscription?.cancel(); // Asegurar limpieza de recursos
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Obtener dimensiones de pantalla una sola vez
    if (screenWidth == 0) {
      screenWidth = MediaQuery.of(context).size.width;
      screenHeight = MediaQuery.of(context).size.height;
      // Posición inicial centrada suavemente
      naveX = screenWidth / 2 - (naveSize / 2);
      naveY = screenHeight * 0.8; // Posición fija en la parte inferior
    }

    return Scaffold(
      body: Stack(
        children: [
          // Fondo del espacio
          Image.asset(
            'assets/images/fondo.png',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) => Container(color: Colors.black),
          ),
          
          // Dibujar Meteoritos (Usando tus sprites visuales)
          ...meteoritos.map((m) => Positioned(
                left: m.dx,
                top: m.dy,
                child: Image.asset(
                  'assets/images/meteoro.png', 
                  width: meteoritoSize, 
                  height: meteoritoSize,
                  errorBuilder: (_, __, ___) => const Icon(Icons.brightness_3, color: Colors.grey, size: 40)
                ),
              )),

          // Dibujar Nave (Usando tus sprites visuales)
          Positioned(
            left: naveX,
            top: naveY,
            child: Image.asset(
              'assets/images/nave.png', 
              width: naveSize, 
              height: naveSize,
              errorBuilder: (_, __, ___) => const Icon(Icons.airplanemode_active, color: Colors.blue, size: 50)
            ),
          ),

          // Puntuación
          Positioned(
            top: 50,
            left: 20,
            child: Text("Puntos: $puntuacion", style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}