--1. Listar cada solicitud detallando qué unidad de servicio la atendió, quién fue el responsable de esa operación y en qué fecha se realizó la operación asociada.--

USE RRHH;
GO
SELECT 
    S.[NUMERO_SOLICITUD],
    O.[UNIDAD_DE_SERVICIO],
    O.[RESPONSABLE_OPERACIONES],
    O.[FECHA_TRABAJO]
FROM [dbo].[Solicitudes_Movimientos$] AS S
INNER JOIN [dbo].[Operaciones_Unidad$] AS O
    ON S.[ID_OPERACION] = O.[ID_OPERACION]

-- Durante los seis primeros meses del año se han ejecutado 1.582 solicitudes.--


--2. Contar cuántas solicitudes ha procesado cada Unidad de Servicio, ordenado de mayor a menor volumen para identificar cuellos de botella.--

USE RRHH;
GO

SELECT
    O.[UNIDAD_DE_SERVICIO],
    COUNT(S.[NUMERO_SOLICITUD]) AS Total_Solicitudes_Procesadas
FROM [dbo].[Solicitudes_Movimientos$] AS S
INNER JOIN [dbo].[Operaciones_Unidad$] AS O
    ON S.[ID_OPERACION] = O.[ID_OPERACION]
GROUP BY O.[UNIDAD_DE_SERVICIO]
ORDER BY Total_Solicitudes_Procesadas DESC

-- Durante los seis primeros meses del año, de las 400 unidades de servicio existentes, 333 registraron al menos una solicitud procesada. La unidad de servicio Camargo--
-- fue la que gestionó el mayor volumen de solicitudes, con un total de 22 registros, situándose como la unidad con mayor actividad operativa en el período analizado.--


--3. Encontrar qué unidades de servicio están sobrecargadas, filtrando solo aquellas cuyo volumen sea mayor al promedio de solicitudes por unidad, en el mes de junio.--

USE RRHH;
GO

WITH ResumenMes AS (
    SELECT 
        YEAR(O.[FECHA_TRABAJO]) AS Anio,
        MONTH(O.[FECHA_TRABAJO]) AS Mes,
        O.[UNIDAD_DE_SERVICIO], 
        COUNT(S.[NUMERO_SOLICITUD]) AS Total_Solicitudes,
        -- Calculamos el promedio de todas las unidades en este mes específico
        AVG(CAST(COUNT(S.[NUMERO_SOLICITUD]) AS FLOAT)) OVER() AS Promedio_Solicitudes_Mes
    FROM [dbo].[Solicitudes_Movimientos$] AS S 
    INNER JOIN [dbo].[Operaciones_Unidad$] AS O ON S.[ID_OPERACION] = O.[ID_OPERACION] 
    WHERE YEAR(O.[FECHA_TRABAJO]) = 2026 AND MONTH(O.[FECHA_TRABAJO]) = 6
    GROUP BY 
        YEAR(O.[FECHA_TRABAJO]),
        MONTH(O.[FECHA_TRABAJO]),
        O.[UNIDAD_DE_SERVICIO]
)
SELECT 
    Anio,
    Mes,
    [UNIDAD_DE_SERVICIO],
    [Total_Solicitudes],
    [Promedio_Solicitudes_Mes]
FROM ResumenMes
WHERE [Total_Solicitudes] > [Promedio_Solicitudes_Mes] -- Filtra solo las que superan la media--
ORDER BY [Total_Solicitudes] DESC;

-- En el mes de junio, el promedio mensual de solicitudes fue de 2.09. Por lo que 36 unidades de servicio realizaron solicitudes por encima del promedio.--


--4. Numerar de forma secuencial y cronológica las solicitudes atendidas por cada Responsable de Operación usando ROW_NUMBER() y PARTITION BY.--

USE RRHH;
GO

SELECT
    O.[RESPONSABLE_OPERACIONES],
    O.[FECHA_TRABAJO],
    S.[NUMERO_SOLICITUD],
    S.[MOTIVO],
    ROW_NUMBER() OVER (
        PARTITION BY O.[RESPONSABLE_OPERACIONES]
        ORDER BY O.[FECHA_TRABAJO] ASC
    ) AS Correlativo_Por_Responsable
FROM [dbo].[Solicitudes_Movimientos$] AS S
INNER JOIN [dbo].[Operaciones_Unidad$] AS O
    ON S.[ID_OPERACION] = O.[ID_OPERACION]

-- El análisis permitió ordenar las solicitudes atendidas por cada responsable según su fecha de gestión, generando un identificador secuencial para cada una de ellas.--
-- Este enfoque facilita el estudio de la carga operativa individual y constituye una base para futuros análisis relacionados con productividad, distribución del trabajo--
-- y tiempos de respuesta.--


--5. Analizar la distribución de las solicitudes según su motivo en cada Unidad de Servicio, transformando los distintos motivos en columnas para facilitar la comparación--
-- entre unidades.--

USE RRHH;
GO

SELECT *
FROM
(
    SELECT
        O.UNIDAD_DE_SERVICIO,
        S.MOTIVO
    FROM dbo.Solicitudes_Movimientos$ AS S
    INNER JOIN dbo.Operaciones_Unidad$ AS O
        ON S.ID_OPERACION = O.ID_OPERACION
) AS Fuente
PIVOT
(
    COUNT(MOTIVO)
    FOR MOTIVO IN (
        [Baja personal],
        [Solicitud personal],
		[Contrato],
		[Centro],
		[Ausencia],
		[Horario]
    )
) AS TablaPivot
ORDER BY UNIDAD_DE_SERVICIO;

-- La aplicación de la operación PIVOT permitió reorganizar la información de las solicitudes, mostrando de forma comparativa los distintos motivos gestionados por cada--
-- Unidad de Servicio. Este enfoque facilita la identificación de patrones operativos, permitiendo detectar qué tipos de solicitudes son más frecuentes en cada unidad y--
-- proporcionando una visión más clara de la distribución de la actividad dentro del área de Operaciones.--


--6. Identificar las cinco unidades de servicio con mayor actividad operativa durante el período analizado, utilizando funciones de ventana para generar un ranking y
-- facilitar la comparación entre unidades.--

USE RRHH;
GO

WITH TABLA AS(
SELECT
    O.[UNIDAD_DE_SERVICIO],
COUNT(O.[ID_OPERACION]) AS TOT_OPERACIONES,
DENSE_RANK() OVER(ORDER BY COUNT(O.[ID_OPERACION]) DESC) AS RANKING_1,
ROW_NUMBER() OVER(
            ORDER BY COUNT(O.[ID_OPERACION]) DESC, O.[UNIDAD_DE_SERVICIO] ASC
        ) AS RANKING_2
FROM [dbo].[Solicitudes_Movimientos$] AS S
INNER JOIN [dbo].[Operaciones_Unidad$] AS O
    ON S.[ID_OPERACION] = O.[ID_OPERACION]
GROUP BY O.[UNIDAD_DE_SERVICIO]
)
SELECT * FROM TABLA
WHERE RANKING_2 <=5 

-- Los resultados reflejan que la unidad de servicio Camargo ocupa la primera posición del ranking, concentrando el mayor número de operaciones durante el período analizado.--
-- Asimismo, las cinco unidades incluidas en la clasificación representan las áreas con mayor actividad operativa, lo que puede indicar una mayor demanda de gestión de procesos--
-- en comparación con el resto de las unidades.--


--7. Identificar los siete responsables de operaciones que han gestionado el mayor número de operaciones durante el período analizado, utilizando funciones de ventana para--
-- establecer una clasificación jerárquica y facilitar la comparación de la actividad operativa entre responsables.--

USE RRHH;
GO

WITH TABLA AS (
    SELECT
        O.[RESPONSABLE_OPERACIONES],
        COUNT(O.[ID_OPERACION]) AS TOT_OPERACIONES,
        ROW_NUMBER() OVER (
            ORDER BY COUNT(O.[ID_OPERACION]) DESC
        ) AS RANKING
    FROM [dbo].[Solicitudes_Movimientos$] AS S
    INNER JOIN [dbo].[Operaciones_Unidad$] AS O
        ON S.[ID_OPERACION] = O.[ID_OPERACION]
    GROUP BY O.[RESPONSABLE_OPERACIONES]
)
SELECT *
FROM TABLA
WHERE RANKING <= 7;

-- Los resultados obtenidos muestran que Ana Cadavide fue la responsable de operaciones con mayor actividad durante el período analizado, gestionando un total de 150 operaciones.--
-- Además, el ranking pone de manifiesto que la mayor carga operativa se concentró en un reducido grupo de responsables, encabezado por Ana Cadavide, Javier Zapata y José Carroza.-- 