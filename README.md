# DEV-COOLS
Suite de commandes pour les développeur écrit en Pascal (Turbo Pascal ou Free Pascal) fonctionnant sous DOS et Windows.

Le projet DEV-COOLS se veut un peu comme une solution de remplacement de BINUTILS des distributions Linux en Pascal.

<h3>Aperçu</h3>

DEV-COOLS est une suite d’outils de développement regroupant un grand nombre de commandes consacrées à la programmation, à la compilation, à la conversion de code source et à l’analyse de fichiers. L’objectif de l’ensemble est de réunir dans un même environnement des outils couvrant aussi bien les technologies historiques que des langages plus modernes. La suite s’intéresse notamment aux architectures 8080, Z80, 6502, 6809, 8086/8088, 68000 et 80386, ainsi qu’aux formats DOS, Windows et Java. Elle constitue ainsi une véritable boîte à outils destinée au développement, à l’expérimentation et à l’étude de différentes générations de technologies informatiques.

Une partie importante de DEV-COOLS est consacrée aux compilateurs, assembleurs et interpréteurs. La suite permet de travailler avec de nombreux langages tels que Pascal, C, C#, Ada, BASIC, BCPL, COBOL, Fortran, Algol, Modula-2, Modula-3, Oberon, Java, JavaScript, Python, PHP, Perl, Rust, Swift, Lua, LISP, SNOBOL, PL/I et plusieurs autres. Certains compilateurs ciblent volontairement d’anciennes architectures, notamment le 8086/8088, tandis que d’autres produisent du code 80386 et des exécutables Windows 32 bits. DEV-COOLS propose également plusieurs assembleurs, dont des outils pour les processeurs 6502, 8080, Z80, 8086 et Motorola 68000, ce qui lui donne une orientation particulièrement intéressante pour le développement rétro et l’étude des architectures de processeurs.

La suite comporte également une importante collection de transpilateurs et de convertisseurs de code source. Elle peut, par exemple, transformer du Pascal en C, C#, Java, Ada, BCPL, Algol, Modula ou Oberon, convertir du C vers Pascal, Delphi ou Oberon, ou encore traduire de l’Ada vers plusieurs autres langages. Des outils permettent aussi de transformer des données ASCII ou binaires en représentations directement utilisables dans différents langages de programmation. DEV-COOLS ne se limite donc pas à compiler du code : il permet également d’étudier les correspondances entre langages, de réutiliser d’anciens programmes et d’expérimenter différentes façons de représenter un même algorithme.

DEV-COOLS comprend en outre de nombreux outils d’analyse, de débogage et de manipulation des fichiers produits durant le développement. Des désassembleurs prennent en charge plusieurs architectures ainsi que des formats comme les exécutables DOS MZ, Windows PE, fichiers OBJ, ressources Windows, p-Code UCSD ou programmes Atari ST. Des commandes telles que DEBUG, SYMDEB, CV, OBJDUMP, READELF, CREF, BUGFIND ou CODEQL permettent respectivement d’examiner l’exécution d’un programme, ses symboles, ses fichiers objets ou exécutables et de rechercher différents problèmes dans le code. D’autres utilitaires prennent en charge les bibliothèques, l’édition de liens, les ressources, la documentation, les unités compilées Pascal et différents formats de données comme DBF, CSV, SQL, XML, HTML et ELF.

Enfin, DEV-COOLS cherche à couvrir une grande partie du cycle de développement, plutôt qu’à être uniquement une collection de compilateurs. La suite propose des outils pour générer de la documentation, ajouter automatiquement des commentaires au code, produire des références croisées, effectuer des tests de charge, générer du code C aléatoire, convertir des ressources graphiques ou examiner des fichiers binaires. Elle comprend également PasChat, un agent conversationnel spécialisé dans la génération de code Turbo Pascal, pouvant compléter les outils de développement traditionnels par une approche conversationnelle. Par son mélange d’outils modernes, rétro, expérimentaux et pédagogiques, DEV-COOLS se présente donc comme une boîte à outils polyvalente permettant de créer, convertir, compiler, analyser, désassembler, déboguer et documenter des programmes provenant d’environnements informatiques très variés.

<h3>Outils graphiques</h3>

Il possède également plusieurs environnements de développement intégrés, aussi appelés IDE, comme INSURRECTION (DEVENV.PAS) :

<img width="643" height="481" alt="image" src="https://github.com/user-attachments/assets/cc59745f-6863-446a-a953-6d5a96c00f14" />

<img width="639" height="479" alt="image" src="https://github.com/user-attachments/assets/bc6193a5-1ae5-471b-a9d5-54619b45407b" />

<table>
	<tr>
		<td><img width="320" height="240" alt="image" src="https://github.com/user-attachments/assets/10e61475-af1b-4fab-8ff7-967a134608b3" /></td>
		<td><img width="320" height="240" alt="image" src="https://github.com/user-attachments/assets/cc722ca8-3803-4e60-b113-8cc27565b004" /></td>
	</tr>
	<tr>
		<td><img width="320" height="240" alt="image" src="https://github.com/user-attachments/assets/1445b990-b374-4f77-a46c-2690b8fc4cf1" /></td>
		<td><img width="320" height="240" alt="image" src="https://github.com/user-attachments/assets/561653b4-ac1d-46b7-9874-77918051972c" /></td>
	</tr>
	<tr>
		<td><img width="320" height="240" alt="image" src="https://github.com/user-attachments/assets/fde3c499-ad0c-4bba-84e3-a25ad7410892" /></td>
	</tr>
</table>

<ul>	
	<li>Celui-ci prend en charge un éditeur de texte évolué permettant de créer, d’ouvrir, de modifier et d’enregistrer du code source dans de nombreux langages de programmation, notamment ABAP/4, Ada, Assembleur pour les processeurs 8086, 80386 et 68000, C, C#, Java, Lua, Modula-3, Pascal, Oberon, Perl, PHP, PL/1, Power FX, Python, Ruby, Rust, SAS, Snobol, Visual Basic 6, Visual Basic .NET, X++ et plusieurs autres langages.</li>
	<li>Il prend également en charge un éditeur hexadécimal permettant d’afficher et de modifier directement le contenu binaire d’un fichier. Cet éditeur peut être utilisé pour examiner les octets, les adresses mémoire, les structures internes et les valeurs numériques contenues dans différents formats de fichiers.</li>
	<li>Il propose un éditeur de formulaires permettant de concevoir visuellement des interfaces graphiques, notamment celles enregistrées dans les fichiers .FRM de Visual Basic 6. Cet éditeur facilite le placement, le déplacement, l’alignement et le redimensionnement des contrôles à l’intérieur d’une fenêtre.</li>
	<li>Il comprend un explorateur de solutions permettant d’organiser les projets, les fichiers sources, les ressources, les bibliothèques et les dépendances. Cet explorateur prend notamment en charge les fichiers de solution portant l’extension .sln et permet de regrouper plusieurs projets dans un même environnement de travail.</li>
	<li>Il intègre plusieurs terminaux de commande, comme CMD, PowerShell, Bash et AmigaDOS, directement dans son interface. Ces terminaux intégrés peuvent également accéder aux images de disques et aux systèmes de fichiers montés qui sont utilisés par les différents émulateurs disponibles dans l’environnement.</li>
	<li>DEVENV possède plusieurs émulateurs intégrés destinés aux plateformes et aux architectures qui ne fonctionnent pas directement sous Windows. Il peut notamment émuler les systèmes 8086, NES, Amiga, Cray-1, Apple II, Commodore 64, MSX et CoCo 3, ainsi que plusieurs autres ordinateurs, consoles et processeurs historiques.</li>
	<li>Il comprend un débogueur intégré pour les processeurs 6502 et 8086. Celui-ci permet d’exécuter un programme instruction par instruction, d’ajouter des points d’arrêt, d’examiner les registres, de consulter la mémoire et de suivre l’évolution des variables pendant l’exécution du programme. Il peux exécuter directement des exécutables console pour OS/2, Linux et OS-9 (utilisé sur le micro-ordinateur CoCo 3 de Tandy/Radio Shack) sans avoir le système d'exploitation installé.</li>
	<li>Il prend en charge l’utilisation de la souris et du clavier dans les éditeurs, les fenêtres, les formulaires, les terminaux et les émulateurs. Cette compatibilité facilite la navigation dans l’interface ainsi que l’utilisation des programmes exécutés dans les différents environnements émulés.</li>
	<li>Il fournit une aide en ligne complète contenant plus de 1 Mo de documentation. Cette aide peut inclure des descriptions de commandes, des explications sur les langages supportés, des références techniques, des exemples de code et des informations sur les différentes fonctions de l’environnement.</li>
	<li>Il intègre PasChat, un agent conversationnel spécialement conçu pour le langage Pascal. Directement intégré à l’IDE, celui-ci permet de générer du code source Pascal, mais également d’analyser et de modifier le contenu du code existant.</li>
	<li>Enfin, DEVENV prend en charge un mode d’affichage en plein écran pouvant être activé à l’aide du paramètre -maxscreen. Ce mode permet d’agrandir l’espace de travail disponible et d’utiliser la totalité de l’écran pour afficher l’éditeur, les outils de développement ou les systèmes émulés.</li>
</ul>

<h4>Terminal</h4>

L'application DEVENV possède plusieurs terminaux pour répondre aux différentes plateformes de développements :

<table>
	<tr>
		<th>Terminal</th>
		<th>Plateforme visé</th>
		<th>Emulateur</th>
		<th>Compilateur</th>
	</tr>
	<tr>
		<td><b>Invite de commande</b></td>
		<td>DOS, Windows 2, Windows 3</td>
		<td>Emulateur DOS, Emulateur Windows 2</td>
		<td>MASM</td>
	</tr>
	<tr>
		<td><b>PowerShell dev</b></td>
		<td>Windows/Linux</td>
		<td>Système d'exploitation courant</td>
		<td></td>		
	</tr>
	<tr>
		<td><b>Guläm</b></td>
		<td>Atari ST</td>
		<td>Emulateur Atari ST</td>
		<td>AS68</td>		
	</tr>
	<tr>
		<td><b>Apple DOS</b></td>
		<td>Apple II</td>
		<td>Emulateur Apple II</td>
		<td></td>
	</tr>
	<tr>
		<td><b>AmigaDOS</b></td>
		<td>Amiga</td>
		<td>Emulateur Amiga</td>
		<td></td>		
	</tr>
	<tr>
		<td><b>Bash</b></td>
		<td>Linux et UNIX</td>
		<td>Emulateur Linux</td>
		<td></td>		
	</tr>
	<tr>
		<td><b>Norton Commander</b></td>
		<td>Tous les emulateurs</td>
		<td>Emulateurs OS/2, Linux, DOS, CoCo 3, Commodore 64, NES</td>
		<td>MASM</td>		
	</tr>
	<tr>
		<td><b>OS/2 &amp; REXX</b></td>
		<td>OS/2</td>
		<td>Emulateur OS/2</td>
		<td>MASM</td>		
	</tr>
	<tr>
		<td><b>OS-9</b></td>
		<td>CoCo 3 (Color Computer 3) de Tandy/Radio Shack</td>
		<td>Emulateur OS-9</td>
		<td>ASM</td>
	</tr>
	<tr>
		<td><b>FLEX</b></td>
		<td>6809, CoCo,...</td>
		<td>Emulateur 6809</td>
		<td></td>
	</tr>
	<tr>
		<td><b>CP/M-80</b></td>
		<td>8080, Z80, Z8000,...</td>
		<td>Emulateur Z8000</td>
		<td></td>
	</tr>
	<tr>
		<td><b>VMS</b></td>
		<td>VAX</td>
		<td>Emulateur VMS</td>
		<td></td>
	</tr>
	<tr>	
		<td><b>COS</b></td>
		<td>Cray 1</td>
		<td>Emulateur Cray 1</td>
		<td>CAL</td>
	</tr>
</table>

Il possède un navigateur Web nommé BROWSER.PAS :

<img width="637" height="483" alt="image" src="https://github.com/user-attachments/assets/9988c6ee-5996-4ad2-971e-19fbf1d4f5af" />

Il possède un clone de Devpac (DEVPAC.PAS) :

<img width="638" height="481" alt="image" src="https://github.com/user-attachments/assets/a63b10ec-3049-4ed2-8fab-5f3803c77bb0" />

Il possède un clone de GeoBasic intégré le clone de GeoWorks (GEOWORKS.PAS) :

<img width="638" height="479" alt="image" src="https://github.com/user-attachments/assets/79bcc27d-54c0-498c-991b-078418c3b1ca" />

Il possède un clone OSS Personal Pascal (OSSPAS.PAS) :

<img width="639" height="480" alt="image" src="https://github.com/user-attachments/assets/c2b25f96-8a28-4ced-92fc-7ace4f88f426" />

Il possède un clone ST BASIC (STBASIC.PAS) :

<img width="639" height="480" alt="image" src="https://github.com/user-attachments/assets/582e065a-f0f1-416e-bd3e-7f50e37f08f4" />

Il possède également des éditeurs de ressources, comme WORKSHOP.PAS :

<img width="637" height="483" alt="image" src="https://github.com/user-attachments/assets/adb5e822-19f9-4aab-8604-0dfe0ff75615" />

<h2>Liste des fichiers</h2>

Voici la liste des différents fichiers (les commandes) proposés dans DEV-COOLS :

<table>
		<tr>
			<th>Nom</th>
			<th>Description</th>	
		</tr>
 		<tr>
		    <td><b>8080Z80.PAS</b></td>
		    <td>Cette commande permet de convertir un code source assembleur de microprocesseur 8080 en code source Z80.</td>
		</tr>	
		<tr>
			<td><b>ADA2BCPL.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage BCPL (.b).</td>
		</tr>
		<tr>
			<td><b>ADA2C.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage C ANSI/C99 (.c).</td>
		</tr>
		<tr>
			<td><b>ADA2DELP.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage Delphi (.pas).</td>
		</tr>
		<tr>
			<td><b>ADA2MOD2.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage Modula-2 (.mod).</td>
		</tr>
		<tr>
			<td><b>ADA2MOD3.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage Modula-3 (.m3).</td>
		</tr>
		<tr>
			<td><b>ADA2OBER.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage Oberon (.Mod).</td>
		</tr>
		<tr>
			<td><b>ADA2PAS.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage Turbo Pascal/Free Pascal.</td>
		</tr>
		<tr>
			<td><b>ADA2PSP.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage PSP - Pascal Server Pages (.psp).</td>
		</tr>
		<tr>
			<td><b>ADA2RUST.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Ada (.adb) vers le langage Rust (.rs).</td>
		</tr>
		<tr>
			<td><b>ADA86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Ada 83/95 pour de l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>ADACW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Ada 83/95 pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>ABAP86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur ABAP/4 pour de l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>ABAPCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur ABAP/4 pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>AL58C86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de langage de programmation Algol 58 pour l'assembleur des microprocesseurs 8086.</td>
		</tr>
		<tr>
			<td><b>AL58CW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de langage de programmation Algol 58 pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>AL60C86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Algol 60 pour l'assembleur du microprocesseur 8086 ou 8088.</td>
		</tr>
		<tr>
			<td><b>AL60CW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Algol 60 pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>AL68CW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Algol 68 pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>AL68C86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Algol 68 pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>AS68.PAS</b></td>
			<td>Cette commande permet de lancer un clone de l'assembleur Digital Research 68000.</td>
		</tr>
		<tr>
			<td><b>ASC2ABAP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source ABAP/4.</td>
		</tr>	
		<tr>
			<td><b>ASC2ADA.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source ADA.</td>
		</tr>	
		<tr>
			<td><b>ASC2AS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source ActionScript.</td>
		</tr>		
		<tr>
			<td><b>ASC2ASP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source ASP (Active Server Pages).</td>
		</tr>	
		<tr>
			<td><b>ASC2AWK.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source AWK.</td>
		</tr>
		<tr>
			<td><b>ASC2BAS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source BAS.</td>
		</tr>	
		<tr>
			<td><b>ASC2BASH.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source BASH.</td>
		</tr>	
		<tr>
			<td><b>ASC2BCPL.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source BCPL.</td>
		</tr>	
		<tr>
			<td><b>ASC2C.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source C.</td>
		</tr>
		<tr>
			<td><b>ASC2CFM.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source ColdFusion.</td>
		</tr>
		<tr>
			<td><b>ASC2CPP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source C++.</td>
		</tr>	
		<tr>
			<td><b>ASC2CS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source C# (C Sharp).</td>
		</tr>
		<tr>
			<td><b>ASC2CSP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source CSP (C Server Pages).</td>
		</tr>
		<tr>
			<td><b>ASC2JAVA.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source Java.</td>
		</tr>
		<tr>
			<td><b>ASC2JS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source JavaScript.</td>
		</tr>	
		<tr>
			<td><b>ASC2JSP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source JSP (Java Server Pages).</td>
		</tr>
		<tr>
			<td><b>ASC2LOGO.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source Logo.</td>
		</tr>
		<tr>
			<td><b>ASC2LSS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source LotusScript.</td>
		</tr>
  	        <tr>
			<td><b>ASC2PAS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source Pascal.</td>
		</tr>
		<tr>			
			<td><b>ASC2PERL.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source Perl.</td>
		</tr>	
		<tr>			
			<td><b>ASC2PHP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source PHP.</td>
		</tr>		
		<tr>
			<td><b>ASC2PSP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source PSP (Pascal Server Pages).</td>
		</tr>	
		<tr>			
			<td><b>ASC2PY.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source Python.</td>
		</tr>
		<tr>
			<td><b>ASC2REXX.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source REXX.</td>
		</tr>
		<tr>
			<td><b>ASC2RUBY.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source Ruby.</td>
		</tr>
		<tr>
			<td><b>ASC2SAS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier ASCII en code source SAS.</td>
		</tr>
		<tr>
			<td><b>ASM.PAS</b></td>
			<td>Cette commande permet de lancer l'Assembleur Microware OS-9/6809.</td>
		</tr>
		<tr>
			<td><b>ASM430.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur assembleur MSP430.</td>
		</tr>
		<tr>
			<td><b>ASM6502.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de langage de programmation assembleur pour les microprocesseur 6502.</td>
		</tr>
		<tr>
			<td><b>ASM68.PAS</b></td>
			<td>Cette commande permet de lancer le clone du Motorola Macro Assembler (ASM68). Assembleur pour la famille Motorola 68000.</td>
		</tr>
		<tr>
			<td><b>ASM8080.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de langage de programmation assembleur pour les microprocesseur 8080.</td>
		</tr>
		<tr>
			<td><b>ASM86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de langage de programmation assembleur pour les microprocesseur 8086. Cette commande est inspiré de la commande <a href="https://www.gladir.com/OS/CPM86/asm86.htm">ASM86</a> du système d'exploitation CP/M 86.</td>
		</tr>
		<tr>
			<td><b>ASM89.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur assembleur Intel 8089.</td>
		</tr>
		<tr>
			<td><b>ASMZ80.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de langage de programmation assembleur pour les microprocesseur Z80.</td>
		</tr>
		<tr>
			<td><b>ASMZ8000.PAS</b></td>
			<td>Cette commande permet de lancer l'assembleur Zilog Z8000/Z8002.</td>
		</tr>
		<tr>
			<td><b>ASZ8K.PAS</b></td>
			<td>Cette commande permet de lancer l'assembleur Zilog Z8001/Z8002 pour CP/M-8000.</td>
		</tr>
		<tr>
			<td><b>AWK86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur AWK vers l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>AWKCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur AWK pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>BASIC.PAS</b></td>
			<td>Cette commande permet de lancer l'interpréteur de langage de programmation BASIC.</td>
		</tr>
		<tr>
			<td><b>BASIC09.PAS</b></td>
			<td>Cette commande permet de lancer un clone du langage de programmation BASIC09 de Microware (OS-9). Il comprend un analyseur lexical et syntaxique, un compilateur I-code compatible BASIC09 (jetons d'origine), un « binder », un éditeur de procédures, la génération de modules binaires BASIC09 (commande PACK) et une machine virtuelle exécutant les I-codes (basic09 fichier.bas -r procédure).</td>
		</tr>
		<tr>
			<td><b>BCPL86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur BCPL pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>BCPLCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur BCPL vers l'assembleur du microprocesseur 80386 pour Windows 32 bits (Win32 PE).</td>
		</tr>
		<tr>
			<td><b>BIN2A26.PAS</b></td>
			<td>Cette commande permet de convertir la ROM Atari 2600 de format de fichier avec l'extension ".BIN" vers ".A26".</td>
		</tr>
        <tr>
			<td><b>BIN2BGI.PAS</b></td>
			<td>Cette programme permet l'écriture d'entête de la portion du pilote BGI.</td>
		</tr>
		<tr>
			<td><b>BIN2C.PAS</b></td>
			<td>Cette commande permet de convertir un fichier binaire en tableau de code source C.</td>
		</tr>
		<tr>
			<td><b>BIN2CSP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier binaire en tableau de code source CSP (C Server Pages).</td>
		</tr>	
		<tr>
			<td><b>BIN2PAS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier binaire en tableau de code source Pascal.</td>
		</tr>
		<tr>
			<td><b>BIN2PSP.PAS</b></td>
			<td>Cette commande permet de convertir un fichier binaire en tableau de code source PSP (Pascal Server Pages).</td>
		</tr>	
		<tr>
			<td><b>BINLINE.PAS</b></td>
			<td>Cette commande permet de convertir un fichier BIN en code source Pascal Inline.</td>
		</tr>
		<tr>
			<td><b>BROWSER.PAS</b></td>
			<td>Cette commande permet de lancer un navigateur Web.</td>
		</td>
		<tr>
			<td><b>BUGFIND.PAS</b></td>
			<td>Cette commande permet de rechercher des anomalies dans des fichiers.</td>
		</tr>
		<tr>
			<td><b>C.PAS</b></td>
			<td>Cette commande permet de lancer un interpréteur de langage de programmation C.</td>
		</tr>
		<tr>
			<td><b>C2DELPHI.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier «.C» en «.DPR» (Delphi).</td>
		</tr>
		<tr>
			<td><b>C2OBERON.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier «.C» en «.Mod» (Oberon).</td>
		</tr>
		<tr>
			<td><b>C2PAS.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier «.C» en «.PAS».</td>
		</tr>	
		<tr>
			<td><b>CAL.PAS</b></td>
			<td>Cette commande permet de lancer l'assembleur Cray-1 (sous-ensemble).</td>
		</tr>
		<tr>
			<td><b>CC09.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur C pour le microprocesseur 6809.</td>
		</tr>
		<tr>
			<td><b>CC6502.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur C pour le microprocesseur 6502.</td>
		</tr>
		<tr>
			<td><b>CC8086.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur C pour le microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>CCJASMIN.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur C pour le JASMIN (JVM).</td>
		</tr>
		<tr>
			<td><b>CCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur C pour l'assembleur du microprocesseur 80386 (en exécutable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>CF86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur ColdFusion pour l'assembleur du microprocesseur 8086 ou 8088.</td>
		</tr>
		<tr>
			<td><b>CLIPPER86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Clipper pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>CLOJ86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Clojure pour de l'assembleur de microprocesseur 8086 ou 8088.</td>
		</tr>
		<tr>
			<td><b>COBOL86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur COBOL pour 8086/8088.</td>
		</tr>
		<tr>
			<td><b>CODEQL.PAS</b></td>
			<td>Cette commande permet d'utiliser l'outil CodeQL en ligne de commande afin d'analyser automatiquement le code source d'un programme, de créer une base d'analyse et d'exécuter des requêtes permettant de détecter des vulnérabilités, des erreurs de programmation et des problèmes de qualité logicielle.</td>
		</tr>
		<tr>
			<td><b>COM2EXE.PAS</b></td>
			<td>Cette commande permet de convertir un fichier «.COM» en fichier «.EXE»</td>
		</tr>
		<tr>
			<td><b>COMMENT.PAS</b></td>
			<td>Cette commande permet d'ajouter des commentaires en francais dans un fichier source Pascal, C ou C# (champs, constantes, fonctions/procedures et leurs parametres) lorsqu il n y en a pas.</td>
		</tr>
		<tr>
			<td><b>CONVERT.PAS</b></td>
			<td>Cette commande permet de convertir un fichier de code source Pascal en minuscule, majuscule ou capitale. Cette commande est inspiré de la commande CONVERT du Pascal pour FLEX.</td>
		</tr>
		<tr>
			<td><b>CRAYRUN.PAS</b></td>
			<td>Cette commande permnet de lancer l'émulateur Cray-1.</td>
		</tr>
		<tr>
			<td><b>CREF.PAS</b></td>
			<td>Cette commande permet de produire une liste de symboles croisés.</td>
		</tr>
		<tr>
			<td><b>CSC86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur C# (C Sharp) pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>CSCRIPT.PAS</b></td>
			<td>Cette commande permet de lancer l'interpréteur de VBScript console.</td>
		</tr>
		<tr>
			<td><b>CSMITH.PAS</b></td>
			<td>Cette commande permet de lancer un générateur de code C aleatoire.</td>
		</tr>
		<tr>
			<td><b>CSCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur C# (C Sharp) pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>CSV2SQL.PAS</b></td>
			<td>Cette commande permet de convertir un fichier .CSV en format SQL.</td>
		</tr>	
    		<tr>
			<td><b>CV.PAS</b></td>
			<td>Cette commande permet de lancer un clone de CodeView. Cette utilitaire était fournit avec MASM, Microsoft C,...</td>
		</tr>
		<tr>
			<td><b>DBF2HTML.PAS</b></td>
			<td>Cette commande permet de convertir un fichier .DBF (DBase III) en format HTML.</td>
		</tr>
		<tr>
			<td><b>DBF2PAS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier .DBF (DBase III) en format Pascal.</td>
		</tr>	
		<tr>
			<td><b>DBF2SQL.PAS</b></td>
			<td>Cette commande permet de convertir un fichier .DBF (DBase III) en format SQL.</td>
		</tr>
		<tr>
			<td><b>DBF2XML.PAS</b></td>
			<td>Cette commande permet de convertir un fichier .DBF (DBase III) en format XML.</td>
		</tr>
     		<tr>
			 <td><b>DEBUG.PAS</b></td>
			 <td>Cette commande permet de deboguer un programme.</td>
		</tr>
		<tr>
			<td><b>DELPHI.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Delphi (Object Pascal) pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>DEVENV.PAS</b></td>
			<td>Cette commande permet de lancer l'application Insurrection, un clone de Visual Studio.</td>
		</tr>
		<tr>
			<td><b>DEVPAC.PAS</b></td>
			<td>Cette commande permet de lancer un clone graphique de l'environnement de développement Devpac (HiSoft) pour Atari ST et Commodore Amiga avec assembleur 68000, débogueur et émulateur intégré.</td>
		</tr>
		<tr>
			<td><b>DIR.PAS</b></td>
			<td>Cette commande permet d'afficher les fichiers d'un répertoire et de transformer la sortie en CSV, JSON, HTML, PASCAL, SQL, XML,...</td>
		</tr>
		<tr>
			<td><b>DIS6502.PAS</b></td>
			<td>Cette commande permet de désassembler un code binaire de microprocesseur 6502 en langage de programmation assembleur 6502.</td>
		</tr>
		<tr>
			<td><b>DIS6809.PAS</b></td>
			<td>Cette commande permet de désassembler un code binaire de microprocesseur 6809 en langage de programmation assembleur 6809.</td>
		</tr>
		<tr>
			<td><b>DIS8080.PAS</b></td>
			<td>Cette commande permet de désassembler un code binaire de microprocesseur 8080 en langage de programmation assembleur 8080.</td>
		</tr>
		<tr>
			<td><b>DIS8086.PAS</b></td>
			<td>Cette commande permet de désassembler un code binaire de microprocesseur 8086 en langage de programmation assembleur 8086.</td>
		</tr>
		<tr>
			<td><b>DISCRAY1.PAS</b></td>
			<td>Cette commande permet de lancer le désassembleur Cray-1.</td>
		</tr>
		<tr>
			<td><b>DISDCU.PAS</b></td>
			<td>Cette commande permet de décompilateur .DCU vers .PAS</td>
		</tr>
		<tr>
			<td><b>DISEXE.PAS</b></td>
			<td>Cette commande permet de lancer le désassembleur de fichiers EXE (MZ DOS 16 bits / PE Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>DISNT.PAS</b></td>
			<td>Cette commande permet de lancer le désassembleur et analyseur Windows NT PE/COFF.</td>
		</tr>
		<tr>
			<td><b>DISOBJ.PAS</b></td>
			<td>Cette commande permet d'analyser et de désassembler un fichier d'extension «.OBJ».</td>
		</tr>
		<tr>
			<td><b>DISOVL.PAS</b></td>
			<td>Cette commande permet de desassembler un overlay DOS (.OVL).</td>
		</tr>
		<tr>
			<td><b>DISPCODE.PAS</b></td>
			<td>Cette commande permet de lancer le désassembleur de p-Code UCSD p-System.</td>
		</tr>
		<tr>
			<td><b>DISPRG.PAS</b></td>
			<td>Cette commande permet de lancer le désassembler de fichiers .PRG du Atari ST.</td>
		</tr>
		<tr>
			<td><b>DISRES.PAS</b></td>
			<td>Cette commande permert de lancer le desassembleur de fichiers .RES (ressources Windows) vers .RC</td>
		</tr>
		<tr>
			<td><b>DISSYS.PAS</b></td>
			<td>Cette commande permet de lancer le désassembleur de noyaux et pilotes DOS.</td>
		</tr>
		<tr>
			<td><b>DISZ80.PAS</b></td>
			<td>Cette commande permet de désassembler un code binaire de microprocesseur Z80 en langage de programmation assembleur Z80.</td>
		</tr>
		<tr>
			<td><b>DOXYGEN.PAS</b></td>
			<td>Cette commande permet de lancer le générateur de documentation.</td>
		</tr>
		<tr>
			<td><b>DRAW2LGO.PAS</b></td>
			<td>Cette commande permet de convertir les chaines de caractères DRAW du langage de programmation BASIC en instruction du langage de programmation LOGO.</td>
		</tr>
		<tr>
			<td><b>DUMPBIN.PAS</b></td>
			<td>Cette commande permet d'analyser et d'afficher en detail le contenu des fichiers binaires Windows, tels que les executables (.exe), les bibliotheques dynamiques (.dll), les fichiers objets (.obj) et les bibliotheques statiques (.lib), afin d'en examiner les en-tetes, les symboles, les importations, les exportations, les informations PDB et le code machine.</td>
		</tr>
		<tr>
			<td><b>EDASM.PAS</b></td>
			<td>Cette commande permet de lancer un assembleur Apple EDASM compatible 6502.</td>
		</tr>
		<tr>
			<td><b>FNT2PAS.PAS</b></td>
			<td>Cette commande permet de convertir des fichiers de polices de caractères .FNT en code source Pascal.</td>
		</tr>
		<tr>
			<td><b>F77C86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Fortran 77 pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>F77CW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Fortran 77 pour l'assembleur du microprocesseur 80386 pour Windows 32 bits.</td>
		</tr>
		<tr>
			<td><b>GENAM.PAS</b></td>
			<td>Cette commande permet de lancer un clone de l'assembleur Devpac GenAm (HiSoft) pour Commodore Amiga. Assembleur Motorola 68000 a 68060 avec coprocesseurs flottants 68881/68882 et MMU (68851, 68030, 68040), produisant des executables ou des objets linkables au format Hunk (genam -L source.s ; aide avec genam /?), avec les directives OPT A, C, D, L, M, O, O1, O2, P, S, T, W et X.</td>
		</tr>
		<tr>
			<td><b>GEODUMP.PAS</b></td>
			<td>Cette commande permet d'analyser des formats de fichiers PC/GEOS.</td>
		</tr>
		<tr>
			<td><b>GEOWORKS.PAS</b></td>
			<td>Cette commande permet de lancer un clone graphique de l'environnement GeoWorks Ensemble / GeoWorks Pro avec bureau, GeoManager, applications intégrées, GeoBasic, GeoPoint et chargeur de geodes.</td>
		</tr>
		<tr>
			<td><b>GOCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Go pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>HC.PAS</b></td>
			<td>Cette commande permet de lancer le Help Compiler (HC).</td>
		</tr>
	    <tr>
			<td><b>HEXCOM.PAS</b></td>
	        <td>Cette commande permet de charger un HEX (fichier de vidage hexadécimal) et en fait un fichier de format  «.COM».</td>
        </tr>
		<tr>
			<td><b>HEXDUMP.PAS</b></td>
			<td>Cette commande permet d'afficher le contenu d'un fichier en format hexadecimal et d'avoir des formats de sortie comme C, CSV, JSON, HTML, PASCAL, SQL, XML,... Cette commande est inspiré de la commande de Linux.</td>
		</tr>
		<tr>
			<td><b>HTML2TXT.PAS</b></td>
			<td>Cette commande permet de convertir un fichier en HTML en texte seulement (enlève le code HTML).</td>
		</tr>
		<tr>
			<td><b>ICO2PAS.PAS</b></td>
			<td>Cette commande permet de transformer un icône (.ICO) en code source Pascal.</td>
		</tr>
		<tr>
			<td><b>JASMIN.PAS</b></td>
			<td>Cette commande permet d'assembler un fichier source Jasmin (.j) en fichier .class (bytecode Java) compatible avec la JVM.</td>
		</tr>
		<tr>
			<td><b>JAVA2CS.PAS</b></td>
			<td>Cette commande permet de lancer le transpilateur Java vers C#.</td>
		</tr>
		<tr>
			<td><b>JAVAC.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Java complet qui produit des fichiers .class (bytecode de la machine virtuelle Java) a partir de fichiers source .java.</td>
		</tr>
		<tr>
			<td><b>JAVAC86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Java (Java-Lite) pour l'assembleur du microprocesseur 8086.</td>
		</tr>
	    <tr>
			<td><b>JAVACW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Java pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>JOVIAL86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Jovial 73 pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>JPPCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur J++ (Microsoft Visual J++, noyau Java 1.1 + extensions Microsoft) pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>JS86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur JavaScript pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>JSCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur JavaScript vers un executable Windows 32 bits (80386, objet COFF, editeur de liens PE32 interne, option -test).</td>
		</tr>
		<tr>
			<td><b>JVM.PAS</b></td>
			<td>Cette commande permet de lancer la machine virtuelle Java (clone de JVM) qui execute des fichiers .class (bytecode produit par JAVAC.PAS ou javac), avec une bibliotheque Java embarquee et un AWT/Swing minimal affiche en mode graphique.</td>
		</tr>
		<tr>
			<td><b>KOTLIN86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Kotlin pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>LDZ8K.PAS</b></td>
			<td>Cette commande permet de lancer l'éditeur de liens Z8000 x.out pour CP/M-8000.</td>
		</tr>
		<tr>
			<td><b>LIB.PAS</b></td>
			<td>Cette commande permet de lancer le gestionnaire de bibliothèques compatible Microsoft.</td>
		</tr>
		<tr>
			<td><b>LINK.PAS</b></td>
			<td>Cette commande permet de lancer le fabricant de liaison.</td>
		</tr>
		<tr>
			<td><b>LINK68.PAS</b></td>
			<td>Cette commande permet de lancer un clone du linker Digital Research/Alcyon pour Atari ST.</td>
		</tr>
		<tr>
			<td><b>LISP86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur LISP pour de l'assembleur du microprocesseur 8086/8088.</td>
		</tr>
		<tr>
			<td><b>LOGO.PAS</b></td>
			<td>Cette commande permet de lancer l'interpréteur de commande du langage de programmation LOGO. Il supporte aussi la tortue.</td>
		</tr>
		<tr>
			<td><b>LUA86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de langage de programmation Lua pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>LUACW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Lua vers un executable Windows 32 bits.</td>
		</tr>
		<tr>
			<td><b>MASM.PAS</b></td>
			<td>Cette commande permet de lancer le Macro Assembler (compilateur assembleur 8086 créant des fichiers .OBJ).</td>
		</tr>
		<tr>
			<td><b>ML.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Macro Assembler (ML.EXE) 80386/Win32.</td>
		</tr>
		<tr>
			<td><b>MOD2CW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Modula-2 pour l'assembleur du microprocesseur 80386 pour Windows 32 bits.</td>
		</tr>
		<tr>
			<td><b>MOD3CW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Modula-3 pour l'assembleur du microprocesseur 80386 pour Windows 32 bits.</td>
		</tr>
		<tr>
			<td><b>MODII86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Modula-2 pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>MODIII86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Modula-3 pour de l'assembleur de microprocesseur 8086 ou 8088.</td>
		</tr>
		<tr>
			<td><b>NES.PAS</b></td>
			<td>Cette commande permet de lancer un émulateur NES.</td>
		</tr>
		<tr>
			<td><b>NJS2CS.PAS</b></td>
			<td>Cette commande permet de lancer le transpilateur Node.js (JavaScript) vers C#.</td>
		</tr>
		<tr>
			<td><b>NJS2JAVA.PAS</b></td>
			<td>Cette commande permet de lancer le transpilateur Node.js (JavaScript) vers Java.</td>
		</tr>
		<tr>
			<td><b>NM.PAS</b></td>
			<td>Cette commande permet d'afficher la table des symboles d'un fichier objet, d'une bibliothèque statique ou d'un exécutable.</td>
		</tr>
		<tr>
			<td><b>NOCODE.PAS</b></td>
			<td>Cette commande permet de lancer un clone de Snowman (nocode), un désassembleur et décompilateur C/C++ pour les exécutables x86 (ELF 32/64 bits, PE32/PE32+, DOS MZ et COM).</td>
		</tr>
		<tr>
			<td><b>OBERON86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Oberon pour l'assembleur du microprocesseur 8086.</td>
		</td>
		<tr>
			<td><b>OBERCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Oberon pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>OBJDUMP.PAS</b></td>
			<td>Cette commande permet d'analyser des fichiers objets, bibliothèques et exécutables afin d'afficher leurs entêtes, sections, symboles et code désassemblé.</td>
		</tr>
		<tr>
			<td><b>OSSPAS.PAS</b></td>
			<td>Cette commande permet de lancer un clone graphique de OSS Personal Pascal 2.05 (Pascal pour Atari ST) avec compilateur, éditeur de liens et émulateur Atari ST intégré.</td>
		</tr>
		<tr>
			<td><b>PAS2ADA.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Ada (.adb).</td>
		</tr>
		<tr>
			<td><b>PAS2MOD2.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Modula-2 (.mod).</td>
		</tr>
		<tr>
			<td><b>PAS2AL58.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Algol 58 (.a58).</td>
		</tr>
		<tr>
			<td><b>PAS2AL60.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Algol 60 (.a60).</td>
		</tr>
		<tr>
			<td><b>PAS2AL68.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Algol 68 (.a68).</td>
		</tr>
		<tr>
			<td><b>PAS2BCPL.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage BCPL (.b).</td>
		</tr>
		<tr>
			<td><b>PAS2C.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage C (.c).</td>
		</tr>
		<tr>
			<td><b>PAS2CS.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage C# (.cs).</td>
		</tr>
		<tr>
			<td><b>PAS2MOD3.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Modula-3 (.m3).</td>
		</tr>
		<tr>
			<td><b>PAS2HTML.PAS</b></td>
			<td>Cette commande permet de convertir un fichier de code source en syntaxe coloré HTML.</td>
		</tr>
		<tr>
			<td><b>PAS2JAVA.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Java (.java).</td>
		</tr>
		<tr>
			<td><b>PAS2OBER.PAS</b></td>
			<td>Cette commande permet de transpiler un fichier source Turbo Pascal/Free Pascal vers le langage Oberon (.obn).</td>
		</tr>
		<tr>
			<td><b>PAS2RSJ.PAS</b></td>
			<td>Cette commande permet de convertir des constantes Pascal en fichier de ressource RSJ.</td>
		</tr>
		<tr>
			<td><b>PASCHAT.PAS</b></td>
			<td>Cette commande permet de lancer l'agent conversationnel generateur de code Turbo Pascal.</td>
		<tr>
			<td><b>PC8086.PAS</b></td>
			<td>Cette commande permet de lancer un compilateur Pascal générant du code pour l'assembleur du microprocesseur 8086 ou 8088.</td>
		</tr>
		<tr>
			<td><b>PERL.PAS</b></td>
			<td>Cette commande permet de lancer le langage de programmation Perl.</td>
		</tr>
		<tr>
			<td><b>PERL86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Perl pour l'assembleur du microprocesseur 8086 ou 8088.</td>
		</tr>
		<tr>
			<td><b>PERLCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Perl pour l'assembleur du microprocesseur 80386 pour le systeme d'exploitation Windows 32 bits (PE Win32).</td>
		</tr>
		<tr>
			<td><b>PHP2CS.PAS</b></td>
			<td>Cette commande permet de lancer le transpileur PHP vers C#.</td>
		</tr>
		<tr>
			<td><b>PHP86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur PHP pour l'assembleur du microprocesseur 8086 ou 8088.</td>
		</tr>
		<tr>
			<td><b>PHPCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur PHP pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>PL1CW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur PL/1 vers assembleur 80386, 32 bits, pour Windows 32 bits.</td>
		</tr>
		<tr>
			<td><b>PLI86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur PL/I pour 8086/8088.</td>
		</tr>
	    <tr>
			<td><b>PMETER.PAS</b></td>
			<td>Cette commande permet de faire des tests de charge et de performances HTTP/HTTPS, TCP, DNS, fichiers et programmes, à la manière de JMeter (plans .PMT et .JMX, résultats JTL, rapport HTML avec graphiques). Sous Windows et DOS, l'interface graphique (unité Graph) présente l'arbre du plan avec menus déroulants, menu contextuel, couper/copier/coller, ajout de tous les types d'éléments, récepteurs (rapports, arbre de résultats, graphiques) et boîtes de dialogue ; /MENU ouvre le menu texte.</td>
		</tr>
		<tr>
			<td><b>POWFXC32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Power FX pour assembleur du microprocesseur 80386 (Windows PE 32 bits).</td>
		<tr>
			<td><b>PPUINFO.PAS</b></td>
			<td>Cette commande permet de retourner les informations de version d'une unité Free Pascal.</td>
		</tr>
		<tr>
			<td><b>PSCRIPT.PAS</b></td>
			<td>Cette commande permet de lancer l'interpreteur de PascalScript.</td>
		</tr>
		<tr>
			<td><b>PSP86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de PSP (Pascal Server Pages) pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>PSPCW32.PAS</b></td>
			<td>Cette commande permet de compiler du PSP (Pascal Server Pages) pour de l'assembleur du microprocesseur 80386 (en véritable exécutable Windows 32 bits de format EXE PE Windows).</td>
		</tr>
		<tr>
			<td><b>PSYSTEM.PAS</b></td>
			<td>Cette commande permet de lancer l'environnement de commande UCSD p-System.</td>
		<tr>
			<td><b>PYTHCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Python pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>PYTHON86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de Python pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>PYTHON3.PAS</b></td>
			<td>Cette commande est un clone de la commande python3 (Python 3.8).</td>
		</tr>
		<tr>
			<td><b>QPDF.PAS</b></td>
			<td>Cette commande est un clone de la commande qpdf : elle optimise la structure interne d'un fichier PDF (renumérotation, suppression des objets inutiles, flux d'objets, flux xref) et compresse ses flux sans perte (Flate), sans réduire la résolution des images. Elle permet aussi de sélectionner, fusionner, entrelacer, diviser et faire pivoter des pages, ainsi que de superposer des pages d'un autre PDF (--pages, --collate, --split-pages, --rotate, --overlay, --underlay, --empty, --remove-page-labels).</td>
		</tr>
		<tr>
			<td><b>QPUDEP.PAS</b></td>
			<td>Cette commande permet d'afficher les dépendances d'un unité QPU de QuickPascal.</td>
		</tr>
		<tr>
			<td><b>QPUINFO.PAS</b></td>
			<td>Cette commande permet d'afficher les informations sommaires d'un unité QPU de QuickPascal.</td>
		</tr>
		<tr>
			<td><b>QPU2PAS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier .QPU de QuickPascal en code source Pascal.</td>
		</tr>
		<tr>
			<td><b>RC.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur de ressources Windows (.RC -> .RES).</td>
		</tr>
		<tr>
			<td><b>READELF.PAS</b></td>
			<td>Cette commande permet d'afficher des informations sur un ELF.</td>
		</tr>
		<tr>
			<td><b>RELMOD.PAS</b></td>
			<td>Cette commande permet de lancer le convertisseur DRI CP/M-68K vers GEMDOS.</td>
		</tr>
		<tr>
			<td><b>REPASCAL.PAS</b></td>
			<td>Cette commande permet de reformater un fichier source Pascal.</td>
		</tr>
		<tr>
			<td><b>REXX.PAS</b></td>
			<td>Cette commande permet de lancer le langage de programmation REXX.</td>
		</tr>
		<tr>
			<td><b>REXX86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur REXX pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>RGB2HTML.PAS</b></td>
			<td>Cette commande permet de convertir les trois valeurs RGB (RVB) en code couleur HTML.</td>
		</tr>
		<tr>
			<td><b>ROT13PAS.PAS</b></td>
			<td>Cette commande permet d'obscurcir le code Pascal en le transformant avec l'algorithme rot13 sur les identificateurs du programme.</td>
		</tr>
		<tr>
			<td><b>RUBYCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Ruby pour l'assembleur du microprocesseur 80386 pour le systeme d'exploitation Windows 32 bits (PE Win32).</td>
		</tr>
		<tr>
			<td><b>RUST86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Rust vers l'assembleur 8086.</td>
		</tr>
		<tr>
			<td><b>RUSTC.PAS</b></td>
			<td>Cette commande permet de lancer un clone du compilateur Rust (rustc).</td>
		</tr>
		<tr>
			<td><b>RUSTCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Rust pour l'assembleur du microprocesseur 80386 pour Windows (PE Win32).</td>
		</tr>
		<tr>
			<td><b>SAS86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur SAS vers l'assembleur du microprocesseur 8086 (MASM/TASM).</td>
		</tr>
		<tr>
			<td><b>SASCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur SAS pour l'assembleur du microprocesseur 80386 pour le systeme d'exploitation Windows 32 bits (PE Win32).</td>
		</tr>
		<tr>
			<td><b>SNOBCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur SNOBOL4 pour l'assembleur du microprocesseur 80386 pour le systeme d'exploitation Windows 32 bits (PE Win32).</td>
		</tr>	
		<tr>
			<td><b>SNOBOL86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Snobol 4 pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>SPOTBUGS.PAS</b></td>
			<td>Cette commande permet de lancer l'analyseur statique de bytecode Java.</td>
		</tr>
		<tr>
			<td><b>SQL2CSV.PAS</b></td>
			<td>Cette commande permet de convertir un fichier SQL en CSV.</td>
		</tr>
		<tr>
			<td><b>SQL2DBF.PAS</b></td>
			<td>Cette commande permet de convertir un fichier SQL en DBF.</td>
		</tr>
		<tr>
			<td><b>SQL2HTML.PAS</b></td>
			<td>Cette commande permet de convertir un fichier SQL en HTML.</td>
		</tr>
		<tr>
			<td><b>SQL2JSON.PAS</b></td>
			<td>Cette commande permet de convertir un fichier SQL en JSON.</td>
		</tr>
		<tr>
			<td><b>SQL2XML.PAS</b></td>
			<td>Cette commande permet de convertir un fichier SQL en XML.</td>
		</tr>
		<tr>
			<td><b>SQL4CDS.PAS</b></td>
			<td> Cette commande permet de lancer le convertisseur SELECT vers FetchXML, INSERT/UPDATE/DELETE vers HTTP (Dataverse).</td>
		</tr>
		<tr>
			<td><b>SQLCMD.PAS</b></td>
			<td>Cette commande permet de lancer un clone SQL Server en ligne de commande. Lit directement dans un fichier «.MDF».</td>
		</tr>
		<tr>
			<td><b>STBASIC.PAS</b></td>
			<td>Cette commande permet de lancer un clone graphique du bureau et de l'interpreteur ST BASIC de l'Atari ST (fenetres LIST, OUTPUT, COMMAND et EDIT, menus Desk, File, Run, Edit et Debug, graphiques CIRCLE, ELLIPSE, LINEF, FILL, fichiers sequentiels et a acces aleatoire) avec un emulateur Atari ST (Motorola 68000, GEMDOS, BIOS, XBIOS) integre pour executer des programmes «.PRG» (stbasic fichier.bas /E /R /C /X fichier.prg /Q ; aide avec stbasic /?).</td>
		</tr>
		<tr>
			<td><b>SWIFT86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Swift pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>SWIFTW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Swift pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
    	<tr>
			<td><b>SYMDEB.PAS</b></td>
			<td>Cette commande permet de lancer le débogueur DOS. Cette commande est inspiré du SYMDEB du MASM.</td>
		</tr>
    	<tr>
			<td><b>TOKEN2BAS.PAS</b></td>
			<td>Cette commande permet de convertir un fichier de TOKEN (GWBASIC, CoCo,...) de BASIC en BASIC ASCII.</td>
		</tr>
		<tr>
			<td><b>TPC.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Turbo Pascal 7.0 en ligne de commande (clone de TPC.EXE) produisant des exécutables DOS 8086 et des unités au format TPUQ.</td>
		</tr>
		<tr>
			<td><b>TPCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Turbo Pascal multi-cibles : assembleur 80386 et exécutable Windows 32 bits par défaut, exécutable DOS 16 bits en code 8086 natif avec -CD (unités System, Crt, Dos, Strings, Printer et Graph intégrées), et autres cibles (-CZ80, -C6502, -C68000, ...).</td>
		</tr>
		<tr>
			<td><b>TP2JS.PAS</b></td>
			<td>Cette commande permet de compiler un fichier Turbo Pascal en code JavaScript.</td>
		</tr>
		<tr>
			<td><b>TPUINFO.PAS</b></td>
			<td>Cette commande permet de retourner les informations de version d'une unité Turbo Pascal.</td>
		</tr>
		<tr>
			<td><b>TXT2INC.PAS</b></td>
			<td>Cette commande permet de convertir un texte en chaine de caractères entre guillemet pour Pascal.</td>
		</tr>
		<tr>
			<td><b>VAXPAS86.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur VAX Pascal pour l'assembleur du microprocesseur 8086.</td>
		</tr>
		<tr>
			<td><b>VAXPCW32.PAS</b></td>
			<td> Cette commande permet de lancer le compilateur de VAX Pascal pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>VBCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Visual Basic 6 pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>VBNCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur Visual Basic .NET pour l'assembleur du microprocesseur 80386 (en executable Windows 32 bits).</td>
		</tr>
		<tr>
			<td><b>WORKSHOP.PAS</b></td>
			<td>Cette commande permet de lancer l'editeur de ressources.</td>
		</tr>
		<tr>
			<td><b>XPPCW32.PAS</b></td>
			<td>Cette commande permet de lancer le compilateur X++ (Axapta / Microsoft Dynamics AX) pour l'assembleur du microprocesseur 80386 pour le système d'exploitation Windows 32 bits (PE Win32).</td>
		</tr>
	</table>

<h2>Compilation</h2>
	
Les fichiers Pascal n'ont aucune dépendances, il suffit de télécharger le fichier désiré et de le compiler avec Free Pascal avec la syntaxe de commande  :

<pre><b>fpc</b> <i>LEFICHIER.PAS</i></pre>
	
Sinon, vous pouvez également le compiler avec le Turbo Pascal à l'aide de la syntaxe de commande suivante si le programme n'est pas trop gros :	

<pre><b>tpc</b> <i>LEFICHIER.PAS</i></pre>
	
Par exemple, si vous voulez compiler CV.PAS, vous devrez tapez la commande suivante :

<pre><b>fpc</b> CV.PAS</pre>

<h2>Licence</h2>
<ul>
 <li>Le code source est publié sous la licence <a href="https://github.com/gladir/DEV-COOLS/blob/main/LICENSE">MIT</a>.</li>
 <li>Le paquet original est publié sous la licence <a href="https://github.com/gladir/DEV-COOLS/blob/main/LICENSE">MIT</a>.</li>
</ul>

<h2>OSSPAS.PAS</h2>

Cette commande permet de lancer un clone graphique de OSS Personal Pascal 2.05 (Pascal pour Atari ST) : gestionnaire avec bureau GEM et menus déroulants (Desk, File, Options, Special), boîtes de dialogue Compiler Options, Locate Programs, éditeur plein écran à trois espaces fichiers (menus File, Block, Find, Mark, Options), compilateur Pascal (dialecte Personal Pascal : Integer 16 bits, Long_Integer, Real, STRING, LOOP/EXIT IF, OTHERWISE, GEMDOS/BIOS/XBIOS, bibliothèque GEM intégrée) produisant du code natif Motorola 68000 (.O), éditeur de liens générant des programmes GEMDOS (.PRG, .TOS ou .ACC) et émulateur Atari ST intégré (68000, TOS, bibliothèque GEM : menus, fenêtres avec listes de rectangles, dialogues, événements, sélecteur de fichiers, fichiers ressources .RSC avec images et icônes, accessoires de bureau .ACC, compilation modulaire {$M+,E+} avec liaison de plusieurs .O, sous-programmes prédéfinis ALFA, paramètres procéduraux et fonctionnels, PACK/UNPACK, INT, PWROFTEN, RENAME, HANDLE, CHAIN, OPTION, CMD_ARGS/CMD_GETARG, BASEPAGE, FILENAME, CLOCK, bibliothèque AUXSUBS : dates/heures, VT52, écran, IO_Check/IO_Result, directives {$L+}, {$S}, {$U} et {$T}, Real décimal BCD à 11 chiffres, CHAIN avec reprise du programme appelant, GEMDOS complet avec noms insensibles à la casse et Pexec, programmes GEM exécutables en mode /B avec alertes et dialogues simulés ; VDI et AES complets travaillant sur des arbres d'objets en mémoire (y compris G_PROGDEF, ligne A, état des touches Maj/Ctrl/Alt), ce qui permet d'exécuter dans l'émulateur les PASCAL.PRG, COMPILER.PRG, LINKER.PRG et EDITOR.PRG d'origine d'OSS) pour exécuter les programmes, y compris les démos GEMDEMOS fournies avec Personal Pascal (osspas /E fichier.pas /C fichier.pas /L fichier.o /R fichier.prg /P:arguments /B ; aide avec osspas /?). La langue est choisie par la variable d'environnement LANGUAGE (EN pour l'anglais, GR pour l'allemand, français par défaut).

La ligne A de l'émulateur est complète : pixel, ligne, rectangle et polygone avec motifs et modes d'écriture, BITBLT à 16 opérations avec demi-teinte et recouvrement, TEXTBLT avec gras, clair, italique, souligné, contour, ombre, échelle et rotation, lutins, copie raster et remplissage par germe. L'émulateur offre aussi le texte 8×16 (menus, dialogues, console VT52), l'icône des alertes form_alert, les lecteurs A: et C:, les appels AES menu_popup, appl_search, appl_getinfo, objc_sysvar, scrp_*, shel_rdef/wdef, wind_new et rsrc_rcfix, ainsi que des fonctions BIOS/XBIOS complémentaires (Setexc, Setcolor, Gettime, Iorec, Kbdvbase, Giaccess...). Ces primitives sont vérifiées par des programmes .PRG de test (certains écrits en assembleur et assemblés avec DEVPAC.PAS) dans le dossier OSSPAS_TESTS ; voir le fichier LISEZMOI.TXT de ce dossier.

<h2>DEVPAC.PAS</h2>

Cette commande permet de lancer un clone graphique de l'environnement de développement Devpac (HiSoft) pour Atari ST et Commodore Amiga : bureau GEM avec menus déroulants (Desk, File, Search, Options, Program), éditeur de texte, assembleur macro GenST/GenAm 68000 (macros, conditionnels, REPT, INCLUDE, exécutable GEMDOS .PRG ou Amiga Hunk), désassembleur et moniteur/débogueur MonST/MonAm, ainsi qu'un émulateur Motorola 68000 intégré avec TOS (GEMDOS, BIOS, XBIOS, Line-A) et un GEM réimplémenté : VDI complet, AES complet (événements, menus déroulants, fenêtres, objets, formulaires, fichiers ressources .RSC), accessoires de bureau (*.ACC) en multitâche coopératif, menus déroulants indépendants (menu_popup, avec défilement) et sous-menus attachés, enregistrement/relecture d'événements (appl_trecord/appl_tplay), appl_yield/appl_search/appl_getinfo, objc_sysvar, rsrc_rcfix, form_keybd/form_button, vq_cellarray, vsc_form, routines utilisateur vex_*, presse-papiers et shell (scrp_*, shel_get/shel_put), contexte AES propre à chaque fils lancé par Pexec, périphériques émulés (disquettes .ST ou disquette vierge créée à la première écriture, port série, MIDI, imprimante, clavier intelligent IKBD via Ikbdws/Initmous, générateur sonore YM2149 via Dosound avec sortie Beep sous Windows) et AmigaOS simplifié (exec.library et dos.library). Les paramètres /ATARIST (défaut) et /AMIGA choisissent la machine cible, et /FLA: à /FLD: associent une image de disquette à un lecteur. Les fichiers à éditer, assembler (/A), exécuter (/X) ou déboguer (/D) peuvent être indiqués sur la ligne de commande, et /B assemble sans interface graphique (devpac /? pour l'aide). La langue est choisie par la variable d'environnement LANGUAGE (EN pour l'anglais, GR pour l'allemand, français par défaut). L'état de conformité avec le manuel de Devpac 3 est détaillé dans DOC/DEVPAC/ANALYSE.

Options d'exécution dans l'émulateur intégré : <b>/EMUL:programme.prg</b> exécute un programme sans interface graphique (<b>/SHOW</b> l'affiche dans la fenêtre graphique, <b>/TAIL:texte</b> fournit sa ligne de commande, <b>/SCR:fichier</b> écrit l'écran logique de 32000 octets à la fin, <b>/DUMP:adresse:longueur:fichier</b> écrit une zone de mémoire, <b>/TIME:secondes</b> limite la durée). La ligne A de cet émulateur est identique à celle de OSSPAS.PAS.

<h2>DEVENV.PAS : émulateur Atari ST / GEM</h2>

L'émulateur Atari ST de DEVENV (<b>-CATARIST</b>, <b>-emu:ATARIST,programme.prg</b>) s'exécute dans un onglet, comme les autres émulateurs de DEVENV, avec l'émulateur de DEVPAC.PAS : processeur 68000 vérifié instruction par instruction, GEMDOS, BIOS, XBIOS, VDI et AES complets, ligne A, console VT52, écran bitmap monochrome 640×400, sélecteur de fichiers, clavier et souris. Les programmes GEM d'origine (PASCAL.PRG, EDITOR.PRG d'OSS Personal Pascal) s'y exécutent et compilent. Le code est généré dans DEVENV.PAS par <b>OSSPAS_TESTS/devenv_port_st.py</b> (aucune unité ni inclusion supplémentaire) ; le noyau 68000 utilisé par Amiga et -C68000 est inchangé. Limites : un seul onglet Atari ST actif à la fois, Echap ferme l'onglet, pas de son, validé sous Linux seulement (voir OSSPAS_TESTS/LISEZMOI.TXT).

<h2>GEOWORKS.PAS</h2>

Cette commande permet de lancer un clone graphique de l'environnement GeoWorks Ensemble / GeoWorks Pro : écran d'accueil (Welcome), bureau, fenêtres et menus déroulants, GeoManager (fichiers, icônes des geodes, glisser-déposer, arbre des répertoires). Les icônes (48x30 et 64x40), le logo et les fonds d'écran proviennent de GeoWorks Ensemble 1.2.

Applications intégrées : Calculatrice, Horloge, Notepad, Text File Editor, GeoWrite, GeoDraw, GeoCalc, GeoFile, GeoPlanner, GeoDex, GeoBanner, Scrapbook, Preferences, GeoComm, Graph, Universal Installer (paquets «.001»), Screen Dumper, visionneuse de tableurs Lotus «.WK1» / Quattro «.WQ1», Tetris et Solitaire.

<b>Menu du bureau</b> (clic droit sur le bureau ou <b>F11</b>) : applications en cours, lanceur d'applications avec icônes, Extras, Games, Printer Status, Go to GeoManager et sortie vers DOS.

<b>GeoPoint</b> : logiciel de présentation (diapositives, formes, tableaux, graphiques, plan, trieuse, notes, diaporama avec transitions). Les fichiers «.PPT» sont partagés avec POWERPNT.PAS (voir DOC/GEOWORKS_POINT).

<b>GeoBasic</b> : éditeur d'interface (Add Object / Properties) et interpréteur BASIC conforme au manuel geoBASIC (écran texte 40x25 et graphique 320x200, menus, icônes, boîtes de dialogue et bitmaps avec leurs éditeurs, MAINLOOP, PROCESS, ONERR, DEF FN, débogueur pas à pas). Exemples dans DOC/GEOWORKS_BASIC.

<b>Chargeur de geodes</b> «.GEO» avec émulateur 8086 minimal, noyau PC/GEOS logiciel, système d'objets et coprocesseur 8087 (voir DOC/GEOWORKS_API).

Options de la ligne de commande : <b>/?</b> affiche l'aide, <b>/L:langue</b> force la langue (EN, FR ou GR), <b>/BAS:fichier.BAS</b> exécute un programme GeoBasic, <b>/R:application</b> lance une application au démarrage et <b>-maxscreen</b> utilise, sous Free Pascal, la définition d'affichage maximale du pilote 16 couleurs (800x600 avec PtcGraph). La langue peut aussi être choisie par la variable d'environnement LANGUAGE : EN, GR ou français par défaut.
