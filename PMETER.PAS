(* @author: Sylvain Maltais (support@gladir.com)
  @created: 2022
  @version: 2.00
  @website(https://www.gladir.com/dev-cools)
  @abstract(Target: Turbo Pascal 7, Free Pascal 3.2 (DOS, Windows, Linux))
  @description: PMETER - Outil de test de charge et de mesure de
   performances inspire d'Apache JMeter.

  Fonctionnalites :

  1.  Plans de test textuels (.PMT) : groupes d'unites, echantillonneurs,
      minuteries, assertions, extracteurs, transactions, variables, CSV.
  2.  Importation des plans Apache JMeter (.JMX) et exportation vers .JMX.
  3.  Utilisateurs virtuels concurrents (moteur evenementiel non bloquant)
      avec montee en charge (ramp-up), boucles, duree et delai.
  4.  Echantillonneur HTTP/1.1 : GET, POST, PUT, DELETE, HEAD, PATCH,
      OPTIONS, en-tetes, corps, parametres, connexions persistantes
      (keep-alive), transfert par morceaux (chunked), redirections,
      gestionnaire de temoins (cookies), mandataire (proxy), delais.
  5.  HTTPS : WinInet (Windows, fils d'execution CreateThread) et
      OpenSSL charge dynamiquement (Linux/Unix).
  6.  Echantillonneurs TCP, DNS, fichier (ouverture/lecture/ecriture),
      execution de programme et pause (Flow Control Action).
  7.  Assertions : code de reponse, contenu, egalite, en-tete, duree,
      taille. Extracteurs : bornes, JSON, en-tete (correlation).
  8.  Fonctions : ${__threadNum}, ${__iteration}, ${__Random(a,b)},
      ${__RandomString(n)}, ${__time}, ${__counter}, ${__UUID},
      ${__env(NOM)}, ${__P(nom,defaut)}, ${__groupName}.
  9.  Resultats JTL (CSV compatible JMeter), journal texte, rapport
      agrege CSV, resume periodique (summariser) comme JMeter.
  10. Statistiques : moyenne, mediane, 90e/95e/99e centiles, min, max,
      erreurs, debit, Ko/s, APDEX, tableau des erreurs.
  11. Graphiques : console (texte), tableau de bord HTML/SVG et
      graphiques de l'interface graphique (unite Graph).
  12. Generation du rapport a partir d'un fichier JTL existant
      (y compris un fichier produit par Apache JMeter).
  13. Interface graphique (unite Graph : Windows, DOS, ou Linux avec
      -dPMPTC) : arbre du plan, menus deroulants, barre d'outils, menu
      contextuel, couper/copier/coller, glisser-deposer, annulation,
      ajout de tous les types d'elements, panneau des proprietes,
      recepteurs (rapport de synthese, rapport agrege, arbre de
      resultats, graphiques), boites de dialogue de fichiers, de
      recherche/remplacement, de preferences et assistants. Toute
      l'interface est dessinee avec l'unite Graph.
  14. Menu interactif en mode texte (/MENU), assistant de test d'URL,
      criteres de reussite pour l'integration continue (/MAXERROR,
      /MAXAVG).

  Seules les unites DOS et Graph (interface graphique) sont utilisees :
  les API natives (Winsock, WinInet, Kernel32, Shell32 et le
  presse-papiers de User32 sous Windows ; libc et libssl sous Unix)
  sont declarees directement dans des directives de compilation
  conditionnelle.
*)

Program PMETER;

{$IFDEF FPC}
 {$H-}
 {$PACKRECORDS C}
 {$IFDEF WINDOWS}
  {$DEFINE PMNET}
  {$DEFINE PMGUI}
 {$ENDIF}
 {$IFDEF UNIX}
  {$DEFINE PMNET}
  {$LINKLIB c}
  {$LINKLIB dl}
 {$ENDIF}
{$ELSE}
 {$M 16384,0,262144}
{$ENDIF}

{ Interface graphique (unite Graph) : Windows, DOS (Turbo Pascal, Free
  Pascal go32v2 ou msdos). Sous Unix, definir PMPTC pour utiliser les
  unites ptcGraph, ptcCrt et ptcMouse de Free Pascal (avec cthreads). }
{$IFDEF GO32V2}
 {$DEFINE PMGUI}
{$ENDIF}
{$IFDEF MSDOS}
 {$DEFINE PMGUI}
{$ENDIF}
{$IFDEF PMPTC}
 {$DEFINE PMGUI}
{$ENDIF}
{$IFDEF PMGUI}
 {$IFDEF WINDOWS}
  {$DEFINE PMWINGUI}
 {$ELSE}
  {$IFNDEF PMPTC}
   {$DEFINE PMDOSGUI}
  {$ENDIF}
 {$ENDIF}
{$ENDIF}

Uses {$IFDEF PMPTC}cthreads,{$ENDIF}DOS{$IFDEF PMGUI}{$IFDEF PMPTC},ptcGraph,ptcCrt,ptcMouse{$ELSE},Graph{$ENDIF}{$ENDIF};

Const
 PMeterVersion='2.00';
 {$IFDEF FPC}
  MaxVU=2000;
  MaxSteps=500;
  MaxGroups=32;
  MaxLabels=200;
  MaxBlocks=16384;
  BodyCap=262144;
  HdrCap=32768;
  MaxErrTypes=100;
 {$ELSE}
  MaxVU=32;
  MaxSteps=100;
  MaxGroups=8;
  MaxLabels=40;
  MaxBlocks=6;
  BodyCap=8192;
  HdrCap=2048;
  MaxErrTypes=30;
 {$ENDIF}
 MaxVars=64;
 BlockSize=1024;
 MaxSeries=6;
 MaxPts=150;
 HistSize=3601;
 MaxDnsCache=64;
 RecvTmpSize=16384;

  { Types d'elements (TItem.Kind) }
 ikHeader=1;
 ikParam=2;
 akBodyContains=10;
 akBodyNotContains=11;
 akBodyEquals=12;
 akBodyNotEquals=13;
 akHeaderContains=14;
 akHeaderNotContains=15;
 akCodeIs=16;
 akCodeIsNot=17;
 akMaxDuration=18;
 akMinSize=19;
 akMaxSize=20;
 xkBoundary=30;
 xkJson=31;
 xkHeader=32;
  { Recepteurs (Listeners) }
 lkSummary=40;
 lkAggregate=41;
 lkTree=42;
 lkGraph=43;
 lkWriter=44;
 lkHtml=45;
 lkFirst=40;
 lkLast=45;

  { Politique en cas d'erreur d'un echantillon }
 oeContinue=0;
 oeStopThread=1;
 oeStopTest=2;
 oeNextLoop=3;

  { Minuteries }
 tkNone=0;
 tkConstant=1;
 tkUniform=2;
 tkGaussian=3;
 tkOff=$80;        { Bit indiquant une minuterie desactivee }

  { Modes de corps de reponse HTTP }
 bmNone=0;
 bmLength=1;
 bmChunked=2;
 bmClose=3;

  { Etats du decodage par morceaux (chunked) }
 csSize=0;
 csData=1;
 csDataEnd=2;
 csTrailer=3;

  { Couleurs (palette a 16 couleurs de type VGA) }
 clBlack=0;
 clGrid=7;
 clAxis=8;
 clWhite=15;

  { Moteurs de rendu graphique }
 gbText=0;
 gbSvg=1;
 gbBgi=2;      { Unite Graph (interface graphique) }

  { Types de graphiques }
 gkRespTime=1;
 gkThroughput=2;
 gkThreads=3;
 gkPercentiles=4;
 gkDistribution=5;
 gkBytes=6;
 gkLast=6;

Type
 {$IFDEF FPC}
  TSock=PtrInt;
 {$ELSE}
  TSock=LongInt;
 {$ENDIF}
 PStr=^String;
 {$IFDEF FPC}
  TByteArr=Array[0..$7FFFFFF] of Byte;
 {$ELSE}
  TByteArr=Array[0..65519] of Byte;
 {$ENDIF}
 PByteArr=^TByteArr;

 TStepKind=(skHttp,skTcp,skFile,skExec,skPause,skTxBegin,skTxEnd,skDns,
            skOnce,skIf,skLoop,skWhile,skSimple,skCtlEnd);

 PItem=^TItem;
 TItem=Record
  Kind:Byte;
  A,B,C,D:PStr;
  N:LongInt;
  Off:Boolean;       { Element desactive }
  Next:PItem;
 End;

 PStep=^TStep;
 TStep=Record
  Kind:TStepKind;
  Group:Integer;
  Name:String[80];
  Method:String[12];
  Url:PStr;          { HTTP : URL ; TCP : hote:port ; FILE : chemin ;
                       EXEC : programme ; DNS : hote }
  Params:PStr;       { EXEC : parametres ; TCP : donnees a envoyer }
  Body:PStr;         { HTTP : corps de la requete }
  BodyFile:PStr;     { HTTP : fichier contenant le corps }
  BodyData:PByteArr; { Contenu de BodyFile charge en memoire }
  BodyLen:LongInt;
  Expect:PStr;       { TCP : texte attendu ; FILE : mode }
  Cond:PStr;         { Condition d'execution (If Controller) }
  Headers:PItem;
  ParamList:PItem;
  Asserts:PItem;
  Extracts:PItem;
  Timeout:LongInt;
  ConnTimeout:LongInt;
  Think:LongInt;     { Pause apres l'echantillon (ms) }
  TimerKind:Byte;    { Minuterie propre a l'echantillon }
  TimerDelay,TimerRange:LongInt;
  Size:LongInt;      { FILE WRITE : taille ; PAUSE : duree }
  ExitCode:LongInt;  { EXEC : code de sortie attendu (-1 = tous) }
  Follow:Boolean;
  KeepAlive:Boolean;
  Once:Boolean;
  ReadResp:Boolean;
  NeedBody:Boolean;
  LabelIdx:Integer;  { -1 = nom dynamique }
  TxMatch:Integer;   { Index de l'element correspondant (debut/fin de bloc) }
  Disabled:Boolean;  { Element desactive par l'utilisateur }
  Skip:Boolean;      { Desactive, directement ou par un controleur parent }
  Depth:Byte;        { Controleur de boucle : niveau d'imbrication }
 End;

 PGroup=^TGroup;
 TGroup=Record
  Name:String[80];
  Threads:LongInt;
  RampUp:LongInt;      { Secondes }
  Loops:LongInt;       { -1 = infini }
  Duration:LongInt;    { Secondes, 0 = sans limite }
  Delay:LongInt;       { Delai de demarrage en secondes }
  OnError:Byte;
  TimerKind:Byte;
  TimerDelay,TimerRange:LongInt;
  Throughput:Real;     { Echantillons/minute pour le groupe, 0 = illimite }
  FirstStep,LastStep:Integer;
  Disabled:Boolean;
  Headers:PItem;
  Asserts:PItem;
   { Execution }
  Activated:Boolean;
  ActivateAt:Real;
  NextPace:Real;
  Started,Finished:LongInt;
 End;

 PCsv=^TCsv;
 TCsv=Record
  FileName:String;
  Names:String;
  Delim:Char;
  Recycle,StopThread:Boolean;
  Disabled:Boolean;
  Group:Integer;       { 0 = tous les groupes }
  F:Text;
  IsOpen,AtEnd:Boolean;
  Next:PCsv;
 End;

 TSample=Record
  TS,Elapsed,Latency,Connect,Bytes,Sent:LongInt;
  Code:Word;
  Lbl:Word;
  Thread:Word;
  Active:Word;
  Ok:Boolean;
 End;
 PSampleBlock=^TSampleBlock;
 TSampleBlock=Array[0..BlockSize-1] of TSample;

 TLabelStat=Record
  Name:String[80];
  IsTx:Boolean;
  Count,Errors:LongInt;
  SumElapsed,SumSq,SumBytes,SumSent,SumLatency,SumConnect:Real;
  MinE,MaxE:LongInt;
  FirstTS,LastEnd:LongInt;
 End;

 TErrStat=Record
  Lbl:Integer;
  Code:String[60];
  Msg:String[100];
  Count:LongInt;
 End;

 THist=Array[0..HistSize-1] of LongInt;
 PHist=^THist;

 TVUState=(vsWaitStart,vsReady,vsTimer,vsConnect,vsProxy,vsTls,vsSend,
           vsRecv,vsWorker,vsDone);

 PVU=^TVU;
 TVU=Record
  Num:LongInt;
  GNum:LongInt;
  Group:Integer;
  State:TVUState;
  StepIdx:Integer;
  Iter:LongInt;
  WakeAt:Real;
  StopAt:Real;
  TimerDone:Boolean;
  Vars:Array[1..MaxVars] of PStr;
  Cookies:PStr;
   { Transaction en cours }
  TxActive:Boolean;
  TxIdx:Integer;
  TxStart:Real;
  TxOk:Boolean;
  TxBytes,TxSent:LongInt;
  TxMsg:String[100];
   { Connexion }
  Sock:TSock;
  Connected:Boolean;
  ConnHost:String[100];
  ConnPort:Word;
  ConnTls:Boolean;
  Ssl:Pointer;
  Reused,Retried:Boolean;
  PollEv:Byte;
  ProxyPhase:Byte;
   { Requete en cours }
  Url:String;
  Host:String[100];
  Port:Word;
  Path:String;
  Tls:Boolean;
  Method:String[12];
  ReqBuf:PByteArr;
  ReqCap,ReqLen,ReqPos:LongInt;
  HdrBuf:PByteArr;
  HdrLen:LongInt;
  HdrDone:Boolean;
  BodyBuf:PByteArr;
  BodyLen:LongInt;
  Status:Word;
  StatusMsg:String[60];
  ContentLen:LongInt;
  Chunked:Boolean;
  BodyMode:Byte;
  Remain:LongInt;
  ChunkState:Byte;
  ChunkLine:String[20];
  ConnClose:Boolean;
  RecvBytes,SentBytes:LongInt;
  Location:String;
  Redirects:Integer;
  T0,TConn,TFirst,Deadline:Real;
  ConnMs:Real;
  LabelName:String[80];
  LabelIdx:Integer;
  ErrCode:String[60];
  ErrMsg:String[100];
  ReqHdrStart,ReqBodyStart:LongInt;
  FormBody:String;
  SendBody:Boolean;
  Http10,KeepAliveHdr:Boolean;
  TConnStart:Real;
  ProxyReq:String;
  ProxyPos:Integer;
  IsTcp:Boolean;
  UseWorker:Boolean;
  WinAccum,WinLat:Real;
  TxCount,TxFail:LongInt;
  TxLabel:Integer;
  StopNow:Boolean;
  WasStarted:Boolean;
  RelWake,RelStop:Real;
  WReq:Pointer;      { Requete WinInet en cours (Windows, HTTPS) }
  LoopCnt:Array[0..7] of LongInt;  { Compteurs des controleurs de boucle }
  LastOk,Back:Boolean;
 End;

{$IFDEF PMNET}
 {$IFDEF WINDOWS}
Type
 TWinHandle=PtrUInt;
 TWinPoint=Record
  X,Y:LongInt;
 End;
 TWinRect=Record
  Left,Top,Right,Bottom:LongInt;
 End;
 TWinFdSet=Record
  Count:LongWord;
  Arr:Array[0..MaxVU+16] of TSock;
 End;
 TWinTimeVal=Record
  Sec,USec:LongInt;
 End;
 TWinHostEnt=Record
  Name:PChar;
  Aliases:Pointer;
  AddrType,Length:SmallInt;
  AddrList:^PChar;
 End;
 PWinHostEnt=^TWinHostEnt;

  { Requete HTTPS executee par un fil d'execution WinInet. Le fil
    d'execution n'utilise aucune routine de la bibliotheque d'execution
    Pascal (ni chaine, ni tas) : uniquement des tampons fixes. }
 TWinReq=Record
  Host:Array[0..255] of Char;
  Obj:Array[0..2047] of Char;
  Verb:Array[0..15] of Char;
  Headers:Array[0..8191] of Char;
  HeadersLen:LongWord;
  Body:Pointer;
  BodyLen:LongWord;
  Port:Word;
  Secure:LongBool;
  Timeout:LongWord;
   { Resultats }
  Done:LongInt;
  Ok:LongBool;
  Err:LongWord;
  Status:LongWord;
  TStart,TSent,TEnd:Int64;
  RawHdr:Array[0..16383] of Char;
  RawHdrLen:LongWord;
  Resp:PByteArr;
  RespCap:LongWord;
  RespLen:LongWord;
  RespTotal:LongWord;
  Thread:TWinHandle;
 End;
 PWinReq=^TWinReq;

Const
 Dll_kernel32='kernel32.dll';
 Dll_ws2_32='ws2_32.dll';
 Dll_wininet='wininet.dll';
 Dll_user32='user32.dll';
 Dll_shell32='shell32.dll';

 INTERNET_OPEN_TYPE_PRECONFIG=0;
 INTERNET_OPEN_TYPE_PROXY=3;
 INTERNET_SERVICE_HTTP=3;
 INTERNET_FLAG_SECURE=$00800000;
 INTERNET_FLAG_RELOAD=$80000000;
 INTERNET_FLAG_NO_CACHE_WRITE=$04000000;
 INTERNET_FLAG_PRAGMA_NOCACHE=$00000100;
 INTERNET_FLAG_KEEP_CONNECTION=$00400000;
 INTERNET_FLAG_NO_AUTO_REDIRECT=$00200000;
 INTERNET_FLAG_NO_COOKIES=$00080000;
 INTERNET_FLAG_IGNORE_CERT_CN_INVALID=$00001000;
 INTERNET_FLAG_IGNORE_CERT_DATE_INVALID=$00002000;
 INTERNET_OPTION_CONNECT_TIMEOUT=2;
 INTERNET_OPTION_SEND_TIMEOUT=5;
 INTERNET_OPTION_RECEIVE_TIMEOUT=6;
 INTERNET_OPTION_SECURITY_FLAGS=31;
 SECURITY_FLAG_IGNORE_REVOCATION=$00000080;
 SECURITY_FLAG_IGNORE_UNKNOWN_CA=$00000100;
 SECURITY_FLAG_IGNORE_WRONG_USAGE=$00000200;
 HTTP_QUERY_STATUS_CODE=19;
 HTTP_QUERY_RAW_HEADERS_CRLF=22;
 HTTP_QUERY_FLAG_NUMBER=$20000000;

 SW_SHOWNORMAL=1;

 { kernel32 }
Function WinQueryPerformanceCounter(Var C:Int64):LongBool;stdcall;
         external Dll_kernel32 name 'QueryPerformanceCounter';
Function WinQueryPerformanceFrequency(Var F:Int64):LongBool;stdcall;
         external Dll_kernel32 name 'QueryPerformanceFrequency';
Procedure WinGetSystemTimeAsFileTime(Var FT:Int64);stdcall;
          external Dll_kernel32 name 'GetSystemTimeAsFileTime';
Procedure WinSleep(Ms:LongWord);stdcall;external Dll_kernel32 name 'Sleep';
Function WinCreateThread(SecAttr:Pointer;StackSize:PtrUInt;StartAddr:Pointer;
         Param:Pointer;Flags:LongWord;Var ThreadId:LongWord):TWinHandle;stdcall;
         external Dll_kernel32 name 'CreateThread';
Function WinWaitForSingleObject(H:TWinHandle;Ms:LongWord):LongWord;stdcall;
         external Dll_kernel32 name 'WaitForSingleObject';
Function WinCloseHandle(H:TWinHandle):LongBool;stdcall;
         external Dll_kernel32 name 'CloseHandle';
Function WinGetLastError:LongWord;stdcall;external Dll_kernel32 name 'GetLastError';
Function WinSetConsoleCtrlHandler(Handler:Pointer;Add:LongBool):LongBool;stdcall;
         external Dll_kernel32 name 'SetConsoleCtrlHandler';
Function WinGetModuleHandleA(Name:PChar):TWinHandle;stdcall;
         external Dll_kernel32 name 'GetModuleHandleA';
Function WinInterlockedExchange(Var Target:LongInt;Value:LongInt):LongInt;stdcall;
         external Dll_kernel32 name 'InterlockedExchange';

 { ws2_32 (Winsock 2) }
Function WinWSAStartup(Version:Word;Var Data):LongInt;stdcall;
         external Dll_ws2_32 name 'WSAStartup';
Function WinWSAGetLastError:LongInt;stdcall;external Dll_ws2_32 name 'WSAGetLastError';
Function WinSocket(Af,Typ,Protocol:LongInt):TSock;stdcall;external Dll_ws2_32 name 'socket';
Function WinConnect(S:TSock;Var Addr;NameLen:LongInt):LongInt;stdcall;
         external Dll_ws2_32 name 'connect';
Function WinSend(S:TSock;Var Buf;Len,Flags:LongInt):LongInt;stdcall;
         external Dll_ws2_32 name 'send';
Function WinRecv(S:TSock;Var Buf;Len,Flags:LongInt):LongInt;stdcall;
         external Dll_ws2_32 name 'recv';
Function WinCloseSocket(S:TSock):LongInt;stdcall;external Dll_ws2_32 name 'closesocket';
Function WinIoctlSocket(S:TSock;Cmd:LongWord;Var Arg:LongWord):LongInt;stdcall;
         external Dll_ws2_32 name 'ioctlsocket';
Function WinSelect(NFds:LongInt;R,W,E:Pointer;TimeOut:Pointer):LongInt;stdcall;
         external Dll_ws2_32 name 'select';
Function WinGetHostByName(Name:PChar):PWinHostEnt;stdcall;
         external Dll_ws2_32 name 'gethostbyname';
Function WinInetAddr(Cp:PChar):LongWord;stdcall;external Dll_ws2_32 name 'inet_addr';
Function WinGetSockOpt(S:TSock;Level,OptName:LongInt;Var OptVal;
         Var OptLen:LongInt):LongInt;stdcall;external Dll_ws2_32 name 'getsockopt';
Function WinSetSockOpt(S:TSock;Level,OptName:LongInt;Var OptVal;
         OptLen:LongInt):LongInt;stdcall;external Dll_ws2_32 name 'setsockopt';

 { wininet }
Function WinInternetOpenA(Agent:PChar;Access:LongWord;Proxy,Bypass:PChar;
         Flags:LongWord):TWinHandle;stdcall;external Dll_wininet name 'InternetOpenA';
Function WinInternetConnectA(H:TWinHandle;Server:PChar;Port:Word;
         User,Pass:PChar;Service,Flags:LongWord;Ctx:PtrUInt):TWinHandle;stdcall;
         external Dll_wininet name 'InternetConnectA';
Function WinHttpOpenRequestA(H:TWinHandle;Verb,Obj,Version,Referer:PChar;
         Accept:Pointer;Flags:LongWord;Ctx:PtrUInt):TWinHandle;stdcall;
         external Dll_wininet name 'HttpOpenRequestA';
Function WinHttpSendRequestA(H:TWinHandle;Headers:PChar;HeadersLen:LongWord;
         Optional:Pointer;OptionalLen:LongWord):LongBool;stdcall;
         external Dll_wininet name 'HttpSendRequestA';
Function WinInternetReadFile(H:TWinHandle;Buf:Pointer;ToRead:LongWord;
         Var Read:LongWord):LongBool;stdcall;external Dll_wininet name 'InternetReadFile';
Function WinInternetCloseHandle(H:TWinHandle):LongBool;stdcall;
         external Dll_wininet name 'InternetCloseHandle';
Function WinHttpQueryInfoA(H:TWinHandle;Level:LongWord;Buf:Pointer;
         Var Len:LongWord;Var Idx:LongWord):LongBool;stdcall;
         external Dll_wininet name 'HttpQueryInfoA';
Function WinInternetSetOptionA(H:TWinHandle;Option:LongWord;Buf:Pointer;
         Len:LongWord):LongBool;stdcall;external Dll_wininet name 'InternetSetOptionA';

 { user32 }
Function WinShowWindow(Wnd:TWinHandle;Cmd:LongInt):LongBool;stdcall;
         external Dll_user32 name 'ShowWindow';
Function WinInvalidateRect(Wnd:TWinHandle;R:Pointer;Erase:LongBool):LongBool;stdcall;
         external Dll_user32 name 'InvalidateRect';

 { shell32 }
Function WinShellExecuteA(Wnd:TWinHandle;Op,FileName,Params,Dir:PChar;
         Show:LongInt):TWinHandle;stdcall;external Dll_shell32 name 'ShellExecuteA';
 {$ENDIF}

 {$IFDEF UNIX}
Type
 TTimeSpec=Record
  Sec:PtrInt;
  NSec:PtrInt;
 End;
 TPollFd=Record
  Fd:LongInt;
  Events,REvents:SmallInt;
 End;
 TPollArr=Array[0..MaxVU+16] of TPollFd;
 TUnixHostEnt=Record
  Name:PChar;
  Aliases:Pointer;
  AddrType,Length:LongInt;
  AddrList:^PChar;
 End;
 PUnixHostEnt=^TUnixHostEnt;
 TRLimit=Record
  Cur,Max:PtrUInt;
 End;

Const
 POLLIN=1;
 POLLOUT=4;
 POLLERR=8;
 POLLHUP=16;
 {$IFDEF LINUX}
 U_EINPROGRESS=115;
 U_EAGAIN=11;
 U_EINTR=4;
 U_O_NONBLOCK=$800;
 U_SOL_SOCKET=1;
 U_SO_ERROR=4;
 U_CLOCK_MONOTONIC=1;
 U_RLIMIT_NOFILE=7;
 {$ELSE}
 U_EINPROGRESS=36;
 U_EAGAIN=35;
 U_EINTR=4;
 U_O_NONBLOCK=4;
 U_SOL_SOCKET=$FFFF;
 U_SO_ERROR=$1007;
  {$IFDEF DARWIN}
 U_CLOCK_MONOTONIC=6;
  {$ELSE}
 U_CLOCK_MONOTONIC=4;
  {$ENDIF}
 U_RLIMIT_NOFILE=8;
 {$ENDIF}
 U_F_GETFL=3;
 U_F_SETFL=4;

Function CSocket(Domain,Typ,Protocol:LongInt):LongInt;cdecl;external 'c' name 'socket';
Function CConnect(S:LongInt;Var Addr;Len:LongWord):LongInt;cdecl;external 'c' name 'connect';
Function CSend(S:LongInt;Var Buf;Len:PtrUInt;Flags:LongInt):PtrInt;cdecl;external 'c' name 'send';
Function CRecv(S:LongInt;Var Buf;Len:PtrUInt;Flags:LongInt):PtrInt;cdecl;external 'c' name 'recv';
Function CClose(Fd:LongInt):LongInt;cdecl;external 'c' name 'close';
Function CFcntl(Fd,Cmd:LongInt;Arg:PtrInt):LongInt;cdecl;external 'c' name 'fcntl';
Function CPoll(Fds:Pointer;NFds:PtrUInt;Timeout:LongInt):LongInt;cdecl;external 'c' name 'poll';
Function CGetHostByName(Name:PChar):PUnixHostEnt;cdecl;external 'c' name 'gethostbyname';
Function CInetAddr(Cp:PChar):LongWord;cdecl;external 'c' name 'inet_addr';
Function CGetSockOpt(S,Level,Opt:LongInt;Var Val;Var Len:LongWord):LongInt;cdecl;
         external 'c' name 'getsockopt';
Function CSetSockOpt(S,Level,Opt:LongInt;Var Val;Len:LongWord):LongInt;cdecl;
         external 'c' name 'setsockopt';
{$IFDEF LINUX}
Function CErrnoLocation:PLongInt;cdecl;external 'c' name '__errno_location';
{$ELSE}
Function CErrnoLocation:PLongInt;cdecl;external 'c' name '__error';
{$ENDIF}
Function CClockGetTime(Clk:LongInt;Var TS:TTimeSpec):LongInt;cdecl;
         external 'c' name 'clock_gettime';
Function CSignal(Sig:LongInt;Handler:Pointer):Pointer;cdecl;external 'c' name 'signal';
Function CUSleep(Us:LongWord):LongInt;cdecl;external 'c' name 'usleep';
Function CGetRLimit(Res:LongInt;Var RL:TRLimit):LongInt;cdecl;external 'c' name 'getrlimit';
Function CSetRLimit(Res:LongInt;Var RL:TRLimit):LongInt;cdecl;external 'c' name 'setrlimit';
Function CDlOpen(Name:PChar;Flags:LongInt):Pointer;cdecl;external 'dl' name 'dlopen';
Function CDlSym(H:Pointer;Name:PChar):Pointer;cdecl;external 'dl' name 'dlsym';

 { OpenSSL (charge dynamiquement par dlopen, aucune dependance au lien) }
Type
 TSslInitSsl=Function(Opts:QWord;Settings:Pointer):LongInt;cdecl;
 TSslLibInit=Function:LongInt;cdecl;
 TSslMethod=Function:Pointer;cdecl;
 TSslCtxNew=Function(Meth:Pointer):Pointer;cdecl;
 TSslNew=Function(Ctx:Pointer):Pointer;cdecl;
 TSslSetFd=Function(Ssl:Pointer;Fd:LongInt):LongInt;cdecl;
 TSslCtrl=Function(Ssl:Pointer;Cmd:LongInt;LArg:PtrInt;PArg:Pointer):PtrInt;cdecl;
 TSslOp=Function(Ssl:Pointer):LongInt;cdecl;
 TSslGetError=Function(Ssl:Pointer;Ret:LongInt):LongInt;cdecl;
 TSslIO=Function(Ssl:Pointer;Buf:Pointer;Num:LongInt):LongInt;cdecl;
 TSslFree=Procedure(Ssl:Pointer);cdecl;
 {$ENDIF}
{$ENDIF}

Var
  { Plan de test }
 PlanName:String;
 PlanComment:String;
 PlanFile:String;
 Steps:Array[1..MaxSteps] of PStep;
 StepCount:Integer;
 Groups:Array[1..MaxGroups] of PGroup;
 GroupCount:Integer;
 CsvList:PCsv;
 GlobalHeaders:PItem;
 Listeners:PItem;     { Recepteurs : rapports, arbre de resultats, ecriture }
 LastItem:PItem;      { Dernier element cree par AddItem }
 ProxyHost:String;
 ProxyPort:Word;
 UseCookies,UseKeepAlive,SerialGroups:Boolean;
 DefTimeout,DefConnTimeout:LongInt;
 UserAgent:String[100];
 BaseUrl:String;
 ApdexT,ApdexF:LongInt;
 VarCount:Integer;
 VarNames:Array[1..MaxVars] of String[32];
 VarDefs:Array[1..MaxVars] of PStr;
 VarUser:Array[1..MaxVars] of Boolean;  { Variable definie dans le plan }
 PlanLoaded:Boolean;
 IgnoreTimers:Boolean;  { Execution sans pauses (minuteries ignorees) }
 ForceBody:Boolean;     { Conserver le corps des reponses (arbre de resultats) }
  { Surcharges de la ligne de commande }
 OvThreads,OvLoops,OvRampUp,OvDuration:LongInt;
  { Execution }
 VUs:Array[1..MaxVU] of PVU;
 VUCount:LongInt;
 ActiveVU,StartedVU,FinishedVU:LongInt;
 StopSignal:LongInt;
 StopRequested,AbortTest:Boolean;
 GlobalCounter:LongInt;
 TestStartMs,TestEndMs:Real;
 EpochSec,EpochMs:LongInt;
 StartDateStr,EndDateStr:String[20];
 TimerBase:Real;
  { Resultats }
 Labels:Array[1..MaxLabels] of TLabelStat;
 LabelCount:Integer;
 Total:TLabelStat;
 Errs:Array[1..MaxErrTypes] of TErrStat;
 ErrCount:Integer;
 ErrOther:LongInt;
 Blocks:Array[0..MaxBlocks-1] of PSampleBlock;
 SampleCount:LongInt;
 SamplesLost:LongInt;
 Hist:PHist;
 HaveResults:Boolean;
 ResultSource:String;
 MaxThreadsSeen:LongInt;
  { Resume periodique (summariser) }
 IntCount,IntErr:LongInt;
 IntSum:Real;
 IntMin,IntMax:LongInt;
 LastSummary:Real;
 SummaryInterval:LongInt;
  { Sorties }
 JtlName,LogName,HtmlName,CsvName:String;
 JtlFile,LogFile:Text;
 JtlOpen,LogOpen:Boolean;
 Verbose,Quiet,NoChart,ShowGraph,OpenReport:Boolean;
 MaxErrPct,MaxAvgMs:Real;
 RecvTmp:PByteArr;
 {$IFDEF PMGUI}
 GuiCapture:Boolean;   { Conserver le detail des echantillons (arbre de resultats) }
 GuiActive:Boolean;    { L'interface graphique est en cours d'execution }
 {$ENDIF}
  { Graphiques }
 GrBackend:Byte;
 GrCW,GrCH:LongInt;
 ChTitle:String[80];
 ChYUnit:String[20];
 ChNS,ChN:Integer;
 ChData:Array[1..MaxSeries,0..MaxPts] of Real;
 ChXv:Array[0..MaxPts] of Real;
 ChSName:Array[1..MaxSeries] of String[40];
 ChColor:Array[1..MaxSeries] of Byte;
 ChBars:Boolean;
 ChXKind:Byte;
 ChBucket:LongInt;
 TextCanvas:Array[0..23] of String[80];
 SvgOut:^Text;
 {$IFDEF PMNET}
  NetReady:Boolean;
  DnsName:Array[1..MaxDnsCache] of String[100];
  DnsAddr:Array[1..MaxDnsCache] of LongWord;
  DnsCount:Integer;
 {$ENDIF}
 {$IFDEF WINDOWS}
  QpcFreq:Int64;
  WinInet:TWinHandle;
 {$ENDIF}
 {$IFDEF UNIX}
  PollArr:^TPollArr;
  SslLoaded,SslTried:Boolean;
  SslCtx:Pointer;
  SslNewFn:TSslNew;
  SslSetFdFn:TSslSetFd;
  SslCtrlFn:TSslCtrl;
  SslConnectFn:TSslOp;
  SslGetErrorFn:TSslGetError;
  SslWriteFn:TSslIO;
  SslReadFn:TSslIO;
  SslShutdownFn:TSslOp;
  SslFreeFn:TSslFree;
 {$ENDIF}
 {$IFNDEF WINDOWS}
  {$IFNDEF UNIX}
   LastRawMs,DayOffsetMs:Real;
  {$ENDIF}
 {$ENDIF}

{ ====================================================================
  Utilitaires de chaines de caracteres
  ==================================================================== }

Function UpStr(S:String):String;
Var
 I:Integer;
Begin
 For I:=1 to Length(S)do If S[I] in['a'..'z']Then S[I]:=Chr(Ord(S[I])-32);
 UpStr:=S;
End;

Function LoStr(S:String):String;
Var
 I:Integer;
Begin
 For I:=1 to Length(S)do If S[I] in['A'..'Z']Then S[I]:=Chr(Ord(S[I])+32);
 LoStr:=S;
End;

Function Trim(S:String):String;
Begin
 While(Length(S)>0)and(S[1]in[' ',#9,#13,#10])do Delete(S,1,1);
 While(Length(S)>0)and(S[Length(S)]in[' ',#9,#13,#10])do Delete(S,Length(S),1);
 Trim:=S;
End;

Function IStr(L:LongInt):String;
Var
 S:String;
Begin
 Str(L,S);
 IStr:=S;
End;

Function RStr(R:Real;Decimals:Integer):String;
Var
 S:String;
Begin
 Str(R:0:Decimals,S);
 RStr:=S;
End;

Function PadL(S:String;N:Integer):String;
Begin
 While Length(S)<N do S:=' '+S;
 PadL:=S;
End;

Function Dashes(N:Integer):String;
Var
 S:String;
Begin
 If N>255 Then N:=255;
 If N<0 Then N:=0;
 FillChar(S[1],N,'-');
 S[0]:=Chr(N);
 Dashes:=S;
End;

Function PadR(S:String;N:Integer):String;
Begin
 While Length(S)<N do S:=S+' ';
 PadR:=S;
End;

Function Pad0(L:LongInt;N:Integer):String;
Var
 S:String;
Begin
 S:=IStr(L);
 While Length(S)<N do S:='0'+S;
 Pad0:=S;
End;

Function StrToLong(S:String;Def:LongInt):LongInt;
Var
 L:LongInt;
 Err:Integer;
Begin
 S:=Trim(S);
 Val(S,L,Err);
 If(Err<>0)or(S='')Then StrToLong:=Def
                   Else StrToLong:=L;
End;

Function StrToRealDef(S:String;Def:Real):Real;
Var
 R:Real;
 Err:Integer;
Begin
 S:=Trim(S);
 Val(S,R,Err);
 If(Err<>0)or(S='')Then StrToRealDef:=Def
                   Else StrToRealDef:=R;
End;

Function StrToBool(S:String;Def:Boolean):Boolean;
Begin
 S:=UpStr(Trim(S));
 If(S='YES')or(S='Y')or(S='TRUE')or(S='1')or(S='OUI')or(S='O')or(S='ON')Then StrToBool:=True Else
 If(S='NO')or(S='N')or(S='FALSE')or(S='0')or(S='NON')or(S='OFF')Then StrToBool:=False
  Else StrToBool:=Def;
End;

Function BoolStr(B:Boolean):String;
Begin
 If B Then BoolStr:='true'
      Else BoolStr:='false';
End;

Function StartsWith(Const S,Prefix:String):Boolean;
Begin
 StartsWith:=Copy(S,1,Length(Prefix))=Prefix;
End;

Function MinL(A,B:LongInt):LongInt;
Begin
 If A<B Then MinL:=A
        Else MinL:=B;
End;

Function MaxL(A,B:LongInt):LongInt;
Begin
 If A>B Then MaxL:=A
        Else MaxL:=B;
End;

Function MaxR(A,B:Real):Real;
Begin
 If A>B Then MaxR:=A
        Else MaxR:=B;
End;

Function HexVal(C:Char):Integer;
Begin
 Case C of
  '0'..'9':HexVal:=Ord(C)-48;
  'a'..'f':HexVal:=Ord(C)-87;
  'A'..'F':HexVal:=Ord(C)-55;
  Else HexVal:=-1;
 End;
End;

Function HexStr(L:LongInt;Digits:Integer):String;
Const
 HexDigits:String[16]='0123456789abcdef';
Var
 S:String;
 I:Integer;
Begin
 S:='';
 For I:=1 to Digits do Begin
  S:=HexDigits[(L and 15)+1]+S;
  L:=L shr 4;
 End;
 HexStr:=S;
End;

 { Remplace toutes les occurrences de Old par New dans S }
Function ReplaceStr(S:String;Const Old,New:String):String;
Var
 P:Integer;
 R:String;
Begin
 R:='';
 If Old=''Then Begin
  ReplaceStr:=S;
  Exit;
 End;
 P:=Pos(Old,S);
 While P>0 do Begin
  R:=R+Copy(S,1,P-1)+New;
  Delete(S,1,P+Length(Old)-1);
  P:=Pos(Old,S);
 End;
 ReplaceStr:=R+S;
End;

 { Traitement des sequences d'echappement \n \r \t \\ \xHH }
Function Unescape(Const S:String):String;
Var
 I:Integer;
 R:String;
Begin
 R:='';
 I:=1;
 While I<=Length(S)do Begin
  If(S[I]='\')and(I<Length(S))Then Begin
   Inc(I);
   Case S[I]of
    'n':R:=R+#10;
    'r':R:=R+#13;
    't':R:=R+#9;
    '0':R:=R+#0;
    '\':R:=R+'\';
    'x','X':If(I+2<=Length(S))and(HexVal(S[I+1])>=0)and(HexVal(S[I+2])>=0)Then Begin
     R:=R+Chr(HexVal(S[I+1])*16+HexVal(S[I+2]));
     Inc(I,2);
    End
     Else
    R:=R+'\'+S[I];
    Else R:=R+'\'+S[I];
   End;
  End
   Else
  R:=R+S[I];
  Inc(I);
 End;
 Unescape:=R;
End;

Function UrlEncode(Const S:String):String;
Var
 I:Integer;
 R:String;
Begin
 R:='';
 For I:=1 to Length(S)do Begin
  If S[I]in['A'..'Z','a'..'z','0'..'9','-','_','.','~']Then R:=R+S[I] Else
  If S[I]=' 'Then R:=R+'+'
             Else R:=R+'%'+UpStr(HexStr(Ord(S[I]),2));
 End;
 UrlEncode:=R;
End;

Function HtmlEsc(Const S:String):String;
Var
 I:Integer;
 R:String;
Begin
 R:='';
 For I:=1 to Length(S)do Case S[I]of
  '<':R:=R+'&lt;';
  '>':R:=R+'&gt;';
  '&':R:=R+'&amp;';
  '"':R:=R+'&quot;';
  #0..#8,#11,#12,#14..#31:R:=R+' ';
  Else R:=R+S[I];
 End;
 HtmlEsc:=R;
End;

Function HtmlAccents(S:String):String;
Begin
 S:=ReplaceStr(S,'reponse','r&#233;ponse');
 S:=ReplaceStr(S,'Unites','Unit&#233;s');
 S:=ReplaceStr(S,'unites','unit&#233;s');
 S:=ReplaceStr(S,'Debit','D&#233;bit');
 S:=ReplaceStr(S,'Recus','Re&#231;us');
 S:=ReplaceStr(S,'Envoyes','Envoy&#233;s');
 S:=ReplaceStr(S,'Succes','Succ&#232;s');
 S:=ReplaceStr(S,'reseau','r&#233;seau');
 S:=ReplaceStr(S,'(echantillons','(&#233;chantillons');
 HtmlAccents:=S;
End;

Function CsvQ(Const S:String):String;
Var
 I:Integer;
 R:String;
 NeedQ:Boolean;
Begin
 NeedQ:=False;
 For I:=1 to Length(S)do If S[I]in[',','"',#13,#10]Then NeedQ:=True;
 If Not NeedQ Then Begin
  CsvQ:=S;
  Exit;
 End;
 R:='"';
 For I:=1 to Length(S)do Begin
  If S[I]='"'Then R:=R+'""' Else
  If S[I]in[#13,#10]Then R:=R+' '
                    Else R:=R+S[I];
 End;
 CsvQ:=R+'"';
End;

 { Duree en millisecondes vers HH:MM:SS }
Function FmtDuration(Ms:Real):String;
Var
 T:LongInt;
Begin
 If Ms<0 Then Ms:=0;
 T:=Trunc(Ms/1000);
 FmtDuration:=Pad0(T div 3600,2)+':'+Pad0((T div 60)mod 60,2)+':'+Pad0(T mod 60,2);
End;

 { Valeur numerique compacte pour les axes des graphiques }
Function FmtAxis(V:Real):String;
Begin
 If V>=1000000.0 Then FmtAxis:=RStr(V/1000000.0,1)+'M' Else
 If V>=10000.0 Then FmtAxis:=RStr(V/1000.0,0)+'k' Else
 If V>=1000.0 Then FmtAxis:=RStr(V/1000.0,1)+'k' Else
 If(V<10)and(Frac(V)<>0)Then FmtAxis:=RStr(V,2) Else
 If Frac(V)<>0 Then FmtAxis:=RStr(V,1)
               Else FmtAxis:=RStr(V,0);
End;

{ ====================================================================
  Chaines allouees dynamiquement et listes d'elements
  ==================================================================== }

Function NewPStr(Const S:String):PStr;
Var
 P:PStr;
Begin
 GetMem(P,Length(S)+1);
 Move(S,P^,Length(S)+1);
 NewPStr:=P;
End;

Procedure FreePStr(Var P:PStr);
Begin
 If P<>NIL Then FreeMem(P,Length(P^)+1);
 P:=NIL;
End;

Procedure SetPStr(Var P:PStr;Const S:String);
Begin
 FreePStr(P);
 P:=NewPStr(S);
End;

Function PS(P:PStr):String;
Begin
 If P=NIL Then PS:=''
          Else PS:=P^;
End;

Function AddItem(Var List:PItem;Kind:Byte;Const A,B,C,D:String;N:LongInt):PItem;
Var
 P,Q:PItem;
Begin
 New(P);
 P^.Kind:=Kind;
 P^.A:=NewPStr(A);
 P^.B:=NewPStr(B);
 P^.C:=NewPStr(C);
 P^.D:=NewPStr(D);
 P^.N:=N;
 P^.Off:=False;
 P^.Next:=NIL;
 LastItem:=P;
 If List=NIL Then List:=P
  Else
 Begin
  Q:=List;
  While Q^.Next<>NIL do Q:=Q^.Next;
  Q^.Next:=P;
 End;
 AddItem:=P;
End;

Procedure FreeItems(Var List:PItem);
Var
 P:PItem;
Begin
 While List<>NIL do Begin
  P:=List;
  List:=List^.Next;
  FreePStr(P^.A);
  FreePStr(P^.B);
  FreePStr(P^.C);
  FreePStr(P^.D);
  Dispose(P);
 End;
End;

 { Separe "gauche|droite" selon un separateur }
Function SplitAt(Const S:String;Sep:Char;Var Left,Right:String):Boolean;
Var
 P:Integer;
Begin
 P:=Pos(Sep,S);
 If P=0 Then Begin
  Left:=S;
  Right:='';
  SplitAt:=False;
 End
  Else
 Begin
  Left:=Copy(S,1,P-1);
  Right:=Copy(S,P+1,255);
  SplitAt:=True;
 End;
End;

 { Retourne le N-ieme champ (1..) d'une chaine separee par Sep }
Function FieldOf(Const S:String;Sep:Char;N:Integer):String;
Var
 I,Cur:Integer;
 R:String;
Begin
 R:='';
 Cur:=1;
 For I:=1 to Length(S)do Begin
  If S[I]=Sep Then Begin
   If Cur=N Then Begin
    FieldOf:=R;
    Exit;
   End;
   Inc(Cur);
   R:='';
  End
   Else
  R:=R+S[I];
 End;
 If Cur=N Then FieldOf:=R
          Else FieldOf:='';
End;

Function FieldCount(Const S:String;Sep:Char):Integer;
Var
 I,N:Integer;
Begin
 N:=1;
 For I:=1 to Length(S)do If S[I]=Sep Then Inc(N);
 FieldCount:=N;
End;

 { Recherche d'un motif dans un tampon memoire }
Function MemPos(Buf:PByteArr;Len:LongInt;Const Pat:String):LongInt;
Var
 I,J:LongInt;
 Ok:Boolean;
Begin
 MemPos:=-1;
 If(Buf=NIL)or(Length(Pat)=0)Then Exit;
 For I:=0 to Len-Length(Pat)do Begin
  If Buf^[I]=Ord(Pat[1])Then Begin
   Ok:=True;
   For J:=2 to Length(Pat)do If Buf^[I+J-1]<>Ord(Pat[J])Then Begin
    Ok:=False;
    Break;
   End;
   If Ok Then Begin
    MemPos:=I;
    Exit;
   End;
  End;
 End;
End;

 { Recherche sans tenir compte de la casse (en-tetes) }
Function MemPosCI(Buf:PByteArr;Len:LongInt;Const Pat:String):LongInt;
Var
 I,J:LongInt;
 Ok:Boolean;
 P:String;
 C:Char;
Begin
 MemPosCI:=-1;
 If(Buf=NIL)or(Length(Pat)=0)Then Exit;
 P:=UpStr(Pat);
 For I:=0 to Len-Length(P)do Begin
  Ok:=True;
  For J:=1 to Length(P)do Begin
   C:=UpCase(Chr(Buf^[I+J-1]));
   If C<>P[J]Then Begin
    Ok:=False;
    Break;
   End;
  End;
  If Ok Then Begin
   MemPosCI:=I;
   Exit;
  End;
 End;
End;

Function MemStr(Buf:PByteArr;Start,Len:LongInt):String;
Var
 S:String;
 I:LongInt;
Begin
 If Len>255 Then Len:=255;
 If Len<0 Then Len:=0;
 S:='';
 For I:=0 to Len-1 do S:=S+Chr(Buf^[Start+I]);
 MemStr:=S;
End;

{ ====================================================================
  Mesure du temps
  ==================================================================== }

Function RawMs:Real;
{$IFDEF WINDOWS}
Var
 C:Int64;
Begin
 If QpcFreq=0 Then WinQueryPerformanceFrequency(QpcFreq);
 WinQueryPerformanceCounter(C);
 RawMs:=C*1000.0/QpcFreq;
End;
{$ELSE}
 {$IFDEF UNIX}
Var
 TS:TTimeSpec;
Begin
 CClockGetTime(U_CLOCK_MONOTONIC,TS);
 RawMs:=TS.Sec*1000.0+TS.NSec/1000000.0;
End;
 {$ELSE}
Var
 T:Real;
 {$IFDEF MSDOS}
Begin
 T:=MemL[$40:$6C]*54.92549;
 {$ELSE}
 H,M,S,S100:Word;
Begin
 GetTime(H,M,S,S100);
 T:=((H*60.0+M)*60.0+S)*1000.0+S100*10.0;
 {$ENDIF}
 If T+DayOffsetMs<LastRawMs-3600000.0 Then DayOffsetMs:=DayOffsetMs+86400000.0;
 LastRawMs:=T+DayOffsetMs;
 RawMs:=LastRawMs;
End;
 {$ENDIF}
{$ENDIF}

Function NowMs:Real;
Begin
 NowMs:=RawMs-TimerBase;
End;

Function DaysFromCivil(Y,M,D:LongInt):LongInt;
Var
 Era,Yoe,Doy,Doe,Mp:LongInt;
Begin
 If M<=2 Then Dec(Y);
 Era:=Y div 400;
 Yoe:=Y-Era*400;
 If M>2 Then Mp:=M-3
        Else Mp:=M+9;
 Doy:=(153*Mp+2)div 5+D-1;
 Doe:=Yoe*365+Yoe div 4-Yoe div 100+Doy;
 DaysFromCivil:=Era*146097+Doe-719468;
End;

 { Heure courante depuis le 1er janvier 1970 (secondes + millisecondes) }
Procedure EpochNow(Var Sec,Ms:LongInt);
{$IFDEF WINDOWS}
Var
 FT:Int64;
 T:Int64;
Begin
 WinGetSystemTimeAsFileTime(FT);
 T:=FT div 10000-11644473600000;
 Sec:=T div 1000;
 Ms:=T mod 1000;
End;
{$ELSE}
 {$IFDEF UNIX}
Var
 TS:TTimeSpec;
Begin
 CClockGetTime(0,TS);
 Sec:=TS.Sec;
 Ms:=TS.NSec div 1000000;
End;
 {$ELSE}
Var
 Y,Mo,D,DW,H,Mi,S,S100:Word;
Begin
 GetDate(Y,Mo,D,DW);
 GetTime(H,Mi,S,S100);
 Sec:=DaysFromCivil(Y,Mo,D)*86400+LongInt(H)*3600+LongInt(Mi)*60+S;
 Ms:=S100*10;
End;
 {$ENDIF}
{$ENDIF}

 { Horodatage JMeter (millisecondes depuis 1970) d'un decalage relatif
   au debut du test }
Function EpochStr(Off:LongInt):String;
Var
 T,S:LongInt;
Begin
 T:=EpochMs+Off;
 S:=EpochSec+T div 1000;
 EpochStr:=IStr(S)+Pad0(T mod 1000,3);
End;

Function DateTimeStr:String;
Var
 Y,Mo,D,DW,H,Mi,S,S100:Word;
Begin
 GetDate(Y,Mo,D,DW);
 GetTime(H,Mi,S,S100);
 DateTimeStr:=IStr(Y)+'-'+Pad0(Mo,2)+'-'+Pad0(D,2)+' '+
              Pad0(H,2)+':'+Pad0(Mi,2)+':'+Pad0(S,2);
End;

Function TimeStr:String;
Var
 H,Mi,S,S100:Word;
Begin
 GetTime(H,Mi,S,S100);
 TimeStr:=Pad0(H,2)+':'+Pad0(Mi,2)+':'+Pad0(S,2);
End;

{$IFDEF MSDOS}
Function DosKeyPressed:Boolean;
Var
 R:Registers;
Begin
 R.AH:=1;
 Intr($16,R);
 DosKeyPressed:=(R.Flags and FZero)=0;
End;

Function DosReadKey:Word;
Var
 R:Registers;
Begin
 R.AH:=0;
 Intr($16,R);
 DosReadKey:=R.AX;
End;
{$ENDIF}

 { Verification de la touche Echap sous DOS (arret du test) }
Procedure PollKeyboard;
Begin
 {$IFDEF PMGUI}
  If GuiActive Then Exit;
 {$ENDIF}
 {$IFDEF MSDOS}
  If DosKeyPressed Then If Lo(DosReadKey)=27 Then Inc(StopSignal);
 {$ENDIF}
End;

Procedure SleepMs(Ms:LongInt);
{$IFNDEF WINDOWS}
 {$IFNDEF UNIX}
Var
 Target:Real;
 {$ENDIF}
{$ENDIF}
Begin
 If Ms<=0 Then Exit;
 {$IFDEF WINDOWS}
  WinSleep(Ms);
 {$ELSE}
  {$IFDEF UNIX}
   CUSleep(Ms*1000);
  {$ELSE}
   Target:=RawMs+Ms;
   While(RawMs<Target)and(StopSignal=0)do PollKeyboard;
  {$ENDIF}
 {$ENDIF}
End;

{ ====================================================================
  Interruption du test (Ctrl+C sous Windows/Unix, Echap sous DOS)
  ==================================================================== }

{$IFDEF WINDOWS}
Function CtrlHandler(CtrlType:LongWord):LongBool;stdcall;
Begin
 If CtrlType<=1 Then Begin
  Inc(StopSignal);
  CtrlHandler:=True;
 End
  Else
 CtrlHandler:=False;
End;
{$ENDIF}

{$IFDEF UNIX}
Procedure SigIntHandler(Sig:LongInt);cdecl;
Begin
 Inc(StopSignal);
End;
{$ENDIF}

Procedure InstallStopHandler;
Begin
 {$IFDEF WINDOWS}
  WinSetConsoleCtrlHandler(@CtrlHandler,True);
 {$ENDIF}
 {$IFDEF UNIX}
  CSignal(2,@SigIntHandler);
  CSignal(13,Pointer(1));
 {$ENDIF}
End;

Procedure RemoveStopHandler;
Begin
 {$IFDEF WINDOWS}
  WinSetConsoleCtrlHandler(@CtrlHandler,False);
 {$ENDIF}
 {$IFDEF UNIX}
  CSignal(2,NIL);
 {$ENDIF}
End;

(* ====================================================================
  Variables (User Defined Variables) et fonctions ${...}
  ==================================================================== *)

Function VarFind(Const N:String):Integer;
Var
 I:Integer;
 U:String;
Begin
 VarFind:=0;
 U:=UpStr(N);
 For I:=1 to VarCount do If UpStr(VarNames[I])=U Then Begin
  VarFind:=I;
  Exit;
 End;
End;

Function VarAdd(Const N:String):Integer;
Var
 I:Integer;
Begin
 I:=VarFind(N);
 If(I=0)and(VarCount<MaxVars)and(Trim(N)<>'')Then Begin
  Inc(VarCount);
  VarNames[VarCount]:=Trim(N);
  VarDefs[VarCount]:=NIL;
  VarUser[VarCount]:=False;
  I:=VarCount;
 End;
 VarAdd:=I;
End;

Procedure SetGlobalVar(Const N,Value:String);
Var
 I:Integer;
Begin
 I:=VarAdd(N);
 If I>0 Then Begin
  SetPStr(VarDefs[I],Value);
  VarUser[I]:=True;
 End;
End;

Function GetVar(V:PVU;Idx:Integer):String;
Begin
 GetVar:='';
 If(Idx<1)or(Idx>VarCount)Then Exit;
 If(V<>NIL)and(V^.Vars[Idx]<>NIL)Then GetVar:=V^.Vars[Idx]^
                                  Else GetVar:=PS(VarDefs[Idx]);
End;

Procedure SetVUVar(V:PVU;Const N,Value:String);
Var
 I:Integer;
Begin
 I:=VarAdd(N);
 If I=0 Then Exit;
 If V=NIL Then SetPStr(VarDefs[I],Value)
          Else SetPStr(V^.Vars[I],Value);
End;

Function RandomStr(N:Integer;Const Chars:String):String;
Var
 R:String;
 I:Integer;
Begin
 R:='';
 If N>255 Then N:=255;
 For I:=1 to N do Begin
  If Chars=''Then R:=R+Chr(Ord('a')+Random(26))
             Else R:=R+Chars[Random(Length(Chars))+1];
 End;
 RandomStr:=R;
End;

Function UUIDStr:String;
Var
 R:String;
 I:Integer;
Begin
 R:='';
 For I:=1 to 16 do Begin
  If I=7 Then R:=R+HexStr($40+Random(16),2) Else
  If I=9 Then R:=R+HexStr($80+Random(64),2)
         Else R:=R+HexStr(Random(256),2);
  If I in[4,6,8,10]Then R:=R+'-';
 End;
 UUIDStr:=R;
End;

Function Subst(V:PVU;Const S:String):String;Forward;

 { Separe les arguments d'une fonction (virgules hors parentheses) }
Function FuncArg(Const Args:String;N:Integer):String;
Var
 I,Depth,Cur:Integer;
 R:String;
Begin
 R:='';
 Cur:=1;
 Depth:=0;
 For I:=1 to Length(Args)do Begin
  If Args[I]in['(','{']Then Inc(Depth);
  If Args[I]in[')','}']Then Dec(Depth);
  If(Args[I]=',')and(Depth=0)Then Begin
   If Cur=N Then Begin
    FuncArg:=R;
    Exit;
   End;
   Inc(Cur);
   R:='';
  End
   Else
  R:=R+Args[I];
 End;
 If Cur=N Then FuncArg:=R
          Else FuncArg:='';
End;

Function EvalVarExpr(V:PVU;Const Expr:String;Var Found:Boolean):String;
Var
 FName,Args,A1,A2,A3:String;
 P,Idx:Integer;
 L1,L2,Sec,Ms:LongInt;
Begin
 EvalVarExpr:='';
 Found:=True;
 If Copy(Expr,1,2)='__'Then Begin
  P:=Pos('(',Expr);
  If P>0 Then Begin
   FName:=UpStr(Copy(Expr,3,P-3));
   Args:=Copy(Expr,P+1,255);
   If(Args<>'')and(Args[Length(Args)]=')')Then Delete(Args,Length(Args),1);
  End
   Else
  Begin
   FName:=UpStr(Copy(Expr,3,255));
   Args:='';
  End;
  A1:=Subst(V,FuncArg(Args,1));
  A2:=Subst(V,FuncArg(Args,2));
  A3:=FuncArg(Args,3);
  If FName='THREADNUM'Then Begin
   If V<>NIL Then EvalVarExpr:=IStr(V^.GNum)
             Else EvalVarExpr:='1';
  End
   Else
  If FName='ITERATION'Then Begin
   If V<>NIL Then EvalVarExpr:=IStr(V^.Iter)
             Else EvalVarExpr:='1';
  End
   Else
  If(FName='GROUPNAME')or(FName='THREADGROUPNAME')Then Begin
   If(V<>NIL)and(V^.Group>0)Then EvalVarExpr:=Groups[V^.Group]^.Name;
  End
   Else
  If FName='TIME'Then Begin
   EpochNow(Sec,Ms);
   EvalVarExpr:=IStr(Sec)+Pad0(Ms,3);
  End
   Else
  If FName='RANDOM'Then Begin
   L1:=StrToLong(A1,0);
   L2:=StrToLong(A2,L1+100);
   If L2<L1 Then L2:=L1;
   A1:=IStr(L1+Trunc(Random*(L2-L1+1.0)));
   If Trim(A3)<>''Then SetVUVar(V,Trim(A3),A1);
   EvalVarExpr:=A1;
  End
   Else
  If FName='RANDOMSTRING'Then Begin
   A1:=RandomStr(StrToLong(A1,8),A2);
   If Trim(A3)<>''Then SetVUVar(V,Trim(A3),A1);
   EvalVarExpr:=A1;
  End
   Else
  If FName='COUNTER'Then Begin
   Inc(GlobalCounter);
   EvalVarExpr:=IStr(GlobalCounter);
  End
   Else
  If FName='UUID'Then EvalVarExpr:=UUIDStr Else
  If FName='ENV'Then Begin
   A3:=GetEnv(A1);
   If A3=''Then A3:=A2;
   EvalVarExpr:=A3;
  End
   Else
  If(FName='P')or(FName='PROPERTY')Then Begin
   Idx:=VarFind(A1);
   If(Idx>0)and(GetVar(V,Idx)<>'')Then EvalVarExpr:=GetVar(V,Idx)
                                  Else EvalVarExpr:=A2;
  End
   Else
  If FName='URLENCODE'Then EvalVarExpr:=UrlEncode(A1) Else
  If FName='INTSUM'Then EvalVarExpr:=IStr(StrToLong(A1,0)+StrToLong(A2,0))
   Else
  Found:=False;
 End
  Else
 Begin
  Idx:=VarFind(Expr);
  If Idx>0 Then EvalVarExpr:=GetVar(V,Idx)
           Else Found:=False;
 End;
End;

Function Subst(V:PVU;Const S:String):String;
Var
 R,Name,Value:String;
 I,J,Depth:Integer;
 Found:Boolean;
Begin
 If Pos('${',S)=0 Then Begin
  Subst:=S;
  Exit;
 End;
 R:='';
 I:=1;
 While I<=Length(S)do Begin
  If(S[I]='$')and(I<Length(S))and(S[I+1]='{')Then Begin
   J:=I+2;
   Depth:=0;
   While(J<=Length(S))and Not((S[J]='}')and(Depth=0))do Begin
    If S[J]in['(','{']Then Inc(Depth);
    If S[J]in[')']Then Dec(Depth);
    If(S[J]='}')and(Depth>0)Then Dec(Depth);
    Inc(J);
   End;
   If J>Length(S)Then Begin
    R:=R+Copy(S,I,255);
    I:=Length(S)+1;
   End
    Else
   Begin
    Name:=Copy(S,I+2,J-I-2);
    Value:=EvalVarExpr(V,Name,Found);
    If Found Then R:=R+Value
             Else R:=R+'${'+Name+'}';
    I:=J+1;
   End;
  End
   Else
  Begin
   R:=R+S[I];
   Inc(I);
  End;
 End;
 Subst:=R;
End;

 { Evaluation d'une condition simple : a==b, a!=b, a<>b, a<b, a>b ou
   valeur non vide differente de false/0 }
Function EvalCond(V:PVU;Const C:String):Boolean;
Var
 S,L,R:String;
 P:Integer;
 Op:String[2];
 NL,NR:Real;
 Err1,Err2:Integer;
Begin
 S:=Trim(Subst(V,C));
 Op:='';
 P:=Pos('==',S);
 If P>0 Then Op:='==' Else Begin
  P:=Pos('!=',S);
  If P>0 Then Op:='!=' Else Begin
   P:=Pos('<>',S);
   If P>0 Then Op:='!=' Else Begin
    P:=Pos('>=',S);
    If P>0 Then Op:='>=' Else Begin
     P:=Pos('<=',S);
     If P>0 Then Op:='<=' Else Begin
      P:=Pos('>',S);
      If P>0 Then Op:='>' Else Begin
       P:=Pos('<',S);
       If P>0 Then Op:='<';
      End;
     End;
    End;
   End;
  End;
 End;
 If Op=''Then Begin
  S:=LoStr(S);
  EvalCond:=(S<>'')and(S<>'false')and(S<>'0')and(S<>'non')and(S<>'no');
  Exit;
 End;
 L:=Trim(Copy(S,1,P-1));
 If(Op='==')or(Op='!=')or(Op='>=')or(Op='<=')Then R:=Trim(Copy(S,P+2,255))
                                             Else R:=Trim(Copy(S,P+1,255));
 If(Length(L)>=2)and(L[1]in['"',''''])Then L:=Copy(L,2,Length(L)-2);
 If(Length(R)>=2)and(R[1]in['"',''''])Then R:=Copy(R,2,Length(R)-2);
 Val(L,NL,Err1);
 Val(R,NR,Err2);
 If(Err1=0)and(Err2=0)Then Begin
  If Op='=='Then EvalCond:=NL=NR Else
  If Op='!='Then EvalCond:=NL<>NR Else
  If Op='>='Then EvalCond:=NL>=NR Else
  If Op='<='Then EvalCond:=NL<=NR Else
  If Op='>'Then EvalCond:=NL>NR
           Else EvalCond:=NL<NR;
 End
  Else
 Begin
  If Op='=='Then EvalCond:=L=R Else
  If Op='!='Then EvalCond:=L<>R Else
  If Op='>='Then EvalCond:=L>=R Else
  If Op='<='Then EvalCond:=L<=R Else
  If Op='>'Then EvalCond:=L>R
           Else EvalCond:=L<R;
 End;
End;

{ ====================================================================
  Resultats : etiquettes, statistiques, echantillons, erreurs
  ==================================================================== }

Procedure InitStat(Var L:TLabelStat;Const N:String);
Begin
 L.Name:=N;
 L.IsTx:=False;
 L.Count:=0;
 L.Errors:=0;
 L.SumElapsed:=0;
 L.SumSq:=0;
 L.SumBytes:=0;
 L.SumSent:=0;
 L.SumLatency:=0;
 L.SumConnect:=0;
 L.MinE:=MaxLongInt;
 L.MaxE:=0;
 L.FirstTS:=MaxLongInt;
 L.LastEnd:=0;
End;

Function LabelFind(Const N:String):Integer;
Var
 I:Integer;
Begin
 LabelFind:=0;
 For I:=1 to LabelCount do If Labels[I].Name=N Then Begin
  LabelFind:=I;
  Exit;
 End;
End;

Function LabelGet(Const N:String;IsTx:Boolean):Integer;
Var
 I:Integer;
Begin
 I:=LabelFind(N);
 If I=0 Then Begin
  If LabelCount>=MaxLabels-1 Then Begin
   I:=LabelFind('(autres echantillons)');
   If I=0 Then Begin
    Inc(LabelCount);
    InitStat(Labels[LabelCount],'(autres echantillons)');
    I:=LabelCount;
   End;
  End
   Else
  Begin
   Inc(LabelCount);
   InitStat(Labels[LabelCount],N);
   Labels[LabelCount].IsTx:=IsTx;
   I:=LabelCount;
  End;
 End;
 LabelGet:=I;
End;

Procedure UpdateStat(Var L:TLabelStat;TS,Elapsed,Latency,Connect,Bytes,Sent:LongInt;Ok:Boolean);
Begin
 Inc(L.Count);
 If Not Ok Then Inc(L.Errors);
 L.SumElapsed:=L.SumElapsed+Elapsed;
 L.SumSq:=L.SumSq+1.0*Elapsed*Elapsed;
 L.SumBytes:=L.SumBytes+Bytes;
 L.SumSent:=L.SumSent+Sent;
 L.SumLatency:=L.SumLatency+Latency;
 L.SumConnect:=L.SumConnect+Connect;
 If Elapsed<L.MinE Then L.MinE:=Elapsed;
 If Elapsed>L.MaxE Then L.MaxE:=Elapsed;
 If TS<L.FirstTS Then L.FirstTS:=TS;
 If TS+Elapsed>L.LastEnd Then L.LastEnd:=TS+Elapsed;
End;

Procedure AddError(Lbl:Integer;Const Code,Msg:String);
Var
 I:Integer;
Begin
 For I:=1 to ErrCount do If(Errs[I].Lbl=Lbl)and(Errs[I].Code=Code)and(Errs[I].Msg=Msg)Then Begin
  Inc(Errs[I].Count);
  Exit;
 End;
 If ErrCount<MaxErrTypes Then Begin
  Inc(ErrCount);
  Errs[ErrCount].Lbl:=Lbl;
  Errs[ErrCount].Code:=Code;
  Errs[ErrCount].Msg:=Msg;
  Errs[ErrCount].Count:=1;
 End
  Else
 Inc(ErrOther);
End;

Procedure StoreSample(Var S:TSample);
Var
 B:LongInt;
Begin
 B:=SampleCount div BlockSize;
 If B>=MaxBlocks Then Begin
  Inc(SamplesLost);
  Exit;
 End;
 If Blocks[B]=NIL Then Begin
  {$IFNDEF FPC}
   If MaxAvail<SizeOf(TSampleBlock)+32768 Then Begin
    Inc(SamplesLost);
    Exit;
   End;
  {$ENDIF}
  New(Blocks[B]);
 End;
 Blocks[B]^[SampleCount mod BlockSize]:=S;
 Inc(SampleCount);
End;

Procedure GetSample(I:LongInt;Var S:TSample);
Begin
 S:=Blocks[I div BlockSize]^[I mod BlockSize];
End;

Procedure ClearResults;
Var
 I:LongInt;
Begin
 For I:=0 to MaxBlocks-1 do If Blocks[I]<>NIL Then Begin
  Dispose(Blocks[I]);
  Blocks[I]:=NIL;
 End;
 SampleCount:=0;
 SamplesLost:=0;
 LabelCount:=0;
 ErrCount:=0;
 ErrOther:=0;
 InitStat(Total,'TOTAL');
 HaveResults:=False;
 MaxThreadsSeen:=0;
 IntCount:=0;
 IntErr:=0;
 IntSum:=0;
 IntMin:=MaxLongInt;
 IntMax:=0;
 TestStartMs:=0;
 TestEndMs:=0;
 ResultSource:='';
End;

Function ThreadName(V:PVU):String;
Begin
 If(V=NIL)or(V^.Group<1)Then ThreadName:='Thread 1-1'
  Else ThreadName:=Groups[V^.Group]^.Name+' '+IStr(V^.Group)+'-'+IStr(V^.GNum);
End;

Procedure OpenOutputs;
Begin
 JtlOpen:=False;
 LogOpen:=False;
 If JtlName<>''Then Begin
  Assign(JtlFile,JtlName);
  {$I-}Rewrite(JtlFile);{$I+}
  If IOResult<>0 Then WriteLn('Impossible de creer le fichier de resultats ',JtlName)
   Else
  Begin
   JtlOpen:=True;
   WriteLn(JtlFile,'timeStamp,elapsed,label,responseCode,responseMessage,threadName,',
           'dataType,success,failureMessage,bytes,sentBytes,grpThreads,allThreads,',
           'URL,Latency,IdleTime,Connect');
  End;
 End;
 If LogName<>''Then Begin
  Assign(LogFile,LogName);
  {$I-}Rewrite(LogFile);{$I+}
  If IOResult<>0 Then WriteLn('Impossible de creer le fichier de journal des operations !')
   Else
  Begin
   LogOpen:=True;
   WriteLn(LogFile,'PMETER ',PMeterVersion,' - Journal des operations');
   WriteLn(LogFile,'Plan : ',PlanName);
   WriteLn(LogFile,'Debut : ',DateTimeStr);
   WriteLn(LogFile);
  End;
 End;
End;

Procedure CloseOutputs;
Begin
 If JtlOpen Then Close(JtlFile);
 If LogOpen Then Begin
  WriteLn(LogFile);
  WriteLn(LogFile,'Fin : ',DateTimeStr);
  Close(LogFile);
 End;
 JtlOpen:=False;
 LogOpen:=False;
End;

Procedure RecordSample(V:PVU;Lbl:Integer;TS,Elapsed,Latency,Connect,Bytes,Sent:LongInt;
                       Code:Word;Const CodeStr,Msg:String;Ok:Boolean;
                       Const FailMsg,Url:String);
Var
 S:TSample;
 GrpThreads:LongInt;
 ErrText:String;
Begin
 If(Lbl<1)or(Lbl>LabelCount)Then Exit;
 If Elapsed<0 Then Elapsed:=0;
 If TS<0 Then TS:=0;
 UpdateStat(Labels[Lbl],TS,Elapsed,Latency,Connect,Bytes,Sent,Ok);
 If Not Labels[Lbl].IsTx Then Begin
  UpdateStat(Total,TS,Elapsed,Latency,Connect,Bytes,Sent,Ok);
  Inc(IntCount);
  If Not Ok Then Inc(IntErr);
  IntSum:=IntSum+Elapsed;
  If Elapsed<IntMin Then IntMin:=Elapsed;
  If Elapsed>IntMax Then IntMax:=Elapsed;
 End;
 If ActiveVU>MaxThreadsSeen Then MaxThreadsSeen:=ActiveVU;
 S.TS:=TS;
 S.Elapsed:=Elapsed;
 S.Latency:=Latency;
 S.Connect:=Connect;
 S.Bytes:=Bytes;
 S.Sent:=Sent;
 S.Code:=Code;
 S.Lbl:=Lbl;
 If V<>NIL Then S.Thread:=V^.Num
           Else S.Thread:=0;
 S.Active:=ActiveVU;
 S.Ok:=Ok;
 StoreSample(S);
 ErrText:=FailMsg;
 If(ErrText='')and Not Ok Then ErrText:=Msg;
 If Not Ok Then AddError(Lbl,CodeStr,ErrText);
 If(V<>NIL)and(V^.Group>0)Then GrpThreads:=Groups[V^.Group]^.Started-Groups[V^.Group]^.Finished
                          Else GrpThreads:=ActiveVU;
 If JtlOpen Then Begin
  Write(JtlFile,EpochStr(TS),',',Elapsed,',',CsvQ(Labels[Lbl].Name),',',CsvQ(CodeStr),',',
        CsvQ(Msg),',',CsvQ(ThreadName(V)),',text,',BoolStr(Ok),',',CsvQ(FailMsg),',');
  WriteLn(JtlFile,Bytes,',',Sent,',',GrpThreads,',',ActiveVU,',',CsvQ(Url),',',
          Latency,',0,',Connect);
 End;
 If LogOpen Then Begin
  Write(LogFile,PadL(IStr(TS),9),' ms : ',Labels[Lbl].Name,' [',ThreadName(V),'] ',
        Elapsed,' ms, code ',CodeStr,', ',Bytes,' octets');
  If Ok Then WriteLn(LogFile,', succes')
        Else WriteLn(LogFile,', ECHEC : ',ErrText);
 End;
 If Verbose Then Begin
  Write(TimeStr,' ',PadR(Copy(ThreadName(V),1,20),20),' ',PadR(Copy(Labels[Lbl].Name,1,28),28),
        ' ',PadL(IStr(Elapsed),6),' ms ',PadL(CodeStr,4),' ',PadL(IStr(Bytes),8),' o');
  If Ok Then WriteLn(' OK')
        Else WriteLn(' ECHEC : ',Copy(ErrText,1,60));
 End;
End;

{ ====================================================================
  Resume periodique a la maniere du "summariser" de JMeter
  ==================================================================== }

Procedure SummaryLine(Const Prefix:String;Count:LongInt;DurMs,Sum:Real;Mn,Mx,Er:LongInt);
Var
 Rate,Avg,Pct:Real;
Begin
 If DurMs<1 Then DurMs:=1;
 Rate:=Count*1000.0/DurMs;
 If Count>0 Then Begin
  Avg:=Sum/Count;
  Pct:=Er*100.0/Count;
 End
  Else
 Begin
  Avg:=0;
  Pct:=0;
  Mn:=0;
 End;
 Write(Prefix,PadL(IStr(Count),8),' in ',FmtDuration(DurMs),' = ',PadL(RStr(Rate,1),7),
       '/s Avg: ',PadL(RStr(Avg,0),6),' Min: ',PadL(IStr(Mn),6),' Max: ',PadL(IStr(Mx),6),
       ' Err: ',PadL(IStr(Er),6),' (',RStr(Pct,2),'%)');
 If Prefix='summary + 'Then WriteLn(' Active: ',ActiveVU,' Started: ',StartedVU,
                                    ' Finished: ',FinishedVU)
                       Else WriteLn;
End;

Procedure SummaryTick(Force:Boolean);
Var
 N:Real;
Begin
 If Quiet Then Exit;
 N:=NowMs;
 If Not Force Then Begin
  If SummaryInterval<=0 Then Exit;
  If N-LastSummary<SummaryInterval*1000.0 Then Exit;
 End;
 If IntCount>0 Then SummaryLine('summary + ',IntCount,N-LastSummary,IntSum,IntMin,IntMax,IntErr);
 If Total.Count>0 Then
  SummaryLine('summary = ',Total.Count,N,Total.SumElapsed,Total.MinE,Total.MaxE,Total.Errors);
 IntCount:=0;
 IntErr:=0;
 IntSum:=0;
 IntMin:=MaxLongInt;
 IntMax:=0;
 LastSummary:=N;
End;

{ ====================================================================
  Histogramme des temps de reponse (centiles)
  Resolution : 1 ms jusqu'a 1 s, 10 ms jusqu'a 10 s, 100 ms jusqu'a
  100 s, 1 s jusqu'a 1000 s.
  ==================================================================== }

Function HistBucket(Ms:LongInt):Integer;
Begin
 If Ms<0 Then HistBucket:=0 Else
 If Ms<1000 Then HistBucket:=Ms Else
 If Ms<10000 Then HistBucket:=1000+(Ms-1000)div 10 Else
 If Ms<100000 Then HistBucket:=1900+(Ms-10000)div 100 Else
 If Ms<1000000 Then HistBucket:=2800+(Ms-100000)div 1000
               Else HistBucket:=HistSize-1;
End;

Function HistValue(B:Integer):LongInt;
Begin
 If B<1000 Then HistValue:=B Else
 If B<1900 Then HistValue:=1000+LongInt(B-1000)*10 Else
 If B<2800 Then HistValue:=10000+LongInt(B-1900)*100 Else
 If B<3600 Then HistValue:=100000+LongInt(B-2800)*1000
           Else HistValue:=1000000;
End;

 { Construit l'histogramme d'une etiquette (0 = tous les echantillons
   hors transactions). Retourne le nombre d'echantillons. }
Function HistBuild(Lbl:Integer):LongInt;
Var
 I,N:LongInt;
 S:TSample;
Begin
 If Hist=NIL Then New(Hist);
 FillChar(Hist^,SizeOf(THist),0);
 N:=0;
 For I:=0 to SampleCount-1 do Begin
  GetSample(I,S);
  If((Lbl=0)and Not Labels[S.Lbl].IsTx)or(S.Lbl=Lbl)Then Begin
   Inc(Hist^[HistBucket(S.Elapsed)]);
   Inc(N);
  End;
 End;
 HistBuild:=N;
End;

Function HistPct(N:LongInt;P:Real):LongInt;
Var
 Rank,Cum:LongInt;
 I:Integer;
Begin
 HistPct:=0;
 If N<=0 Then Exit;
 Rank:=Trunc(P/100.0*N+0.999999);
 If Rank<1 Then Rank:=1;
 If Rank>N Then Rank:=N;
 Cum:=0;
 For I:=0 to HistSize-1 do Begin
  Inc(Cum,Hist^[I]);
  If Cum>=Rank Then Begin
   HistPct:=HistValue(I);
   Exit;
  End;
 End;
End;

{ ====================================================================
  Plan de test : creation, destruction, valeurs par defaut
  ==================================================================== }

Procedure ResetPlanDefaults;
Begin
 PlanName:='Plan de test';
 PlanComment:='';
 PlanFile:='';
 UseCookies:=True;
 UseKeepAlive:=True;
 SerialGroups:=False;
 DefTimeout:=30000;
 DefConnTimeout:=10000;
 UserAgent:='PMETER/'+PMeterVersion;
 BaseUrl:='';
 ProxyHost:='';
 ProxyPort:=0;
 ApdexT:=500;
 ApdexF:=1500;
End;

Procedure ClearPlan;
Var
 I:Integer;
 C:PCsv;
Begin
 For I:=1 to StepCount do If Steps[I]<>NIL Then Begin
  FreePStr(Steps[I]^.Url);
  FreePStr(Steps[I]^.Params);
  FreePStr(Steps[I]^.Body);
  FreePStr(Steps[I]^.BodyFile);
  FreePStr(Steps[I]^.Expect);
  FreePStr(Steps[I]^.Cond);
  FreeItems(Steps[I]^.Headers);
  FreeItems(Steps[I]^.ParamList);
  FreeItems(Steps[I]^.Asserts);
  FreeItems(Steps[I]^.Extracts);
  If Steps[I]^.BodyData<>NIL Then FreeMem(Steps[I]^.BodyData,Steps[I]^.BodyLen+1);
  Dispose(Steps[I]);
  Steps[I]:=NIL;
 End;
 StepCount:=0;
 For I:=1 to GroupCount do If Groups[I]<>NIL Then Begin
  FreeItems(Groups[I]^.Headers);
  FreeItems(Groups[I]^.Asserts);
  Dispose(Groups[I]);
  Groups[I]:=NIL;
 End;
 GroupCount:=0;
 While CsvList<>NIL do Begin
  C:=CsvList;
  CsvList:=C^.Next;
  If C^.IsOpen Then Close(C^.F);
  Dispose(C);
 End;
 FreeItems(GlobalHeaders);
 FreeItems(Listeners);
 For I:=1 to VarCount do FreePStr(VarDefs[I]);
 VarCount:=0;
 PlanLoaded:=False;
 ResetPlanDefaults;
End;

Function NewGroup(Const Name:String):Integer;
Var
 G:PGroup;
Begin
 NewGroup:=0;
 If GroupCount>=MaxGroups Then Begin
  WriteLn('Trop de groupes d''unites (maximum ',MaxGroups,')');
  Exit;
 End;
 New(G);
 FillChar(G^,SizeOf(TGroup),0);
 G^.Name:=Name;
 G^.Threads:=1;
 G^.RampUp:=0;
 G^.Loops:=1;
 G^.Duration:=0;
 G^.Delay:=0;
 G^.OnError:=oeContinue;
 G^.TimerKind:=tkNone;
 G^.Throughput:=0;
 G^.FirstStep:=StepCount+1;
 G^.LastStep:=StepCount;
 G^.Headers:=NIL;
 G^.Asserts:=NIL;
 Inc(GroupCount);
 Groups[GroupCount]:=G;
 NewGroup:=GroupCount;
End;

Function NewStep(Kind:TStepKind):PStep;
Var
 S:PStep;
Begin
 NewStep:=NIL;
 If GroupCount=0 Then If NewGroup('Groupe d''unites')=0 Then Exit;
 If StepCount>=MaxSteps Then Begin
  WriteLn('Trop d''elements dans le plan (maximum ',MaxSteps,')');
  Exit;
 End;
 New(S);
 FillChar(S^,SizeOf(TStep),0);
 S^.Kind:=Kind;
 S^.Group:=GroupCount;
 S^.Method:='GET';
 S^.Follow:=True;
 S^.KeepAlive:=True;
 S^.ReadResp:=True;
 S^.ExitCode:=0;
 S^.LabelIdx:=-1;
 Case Kind of
  skHttp:S^.Name:='Requete HTTP';
  skTcp:S^.Name:='Requete TCP';
  skFile:S^.Name:='Fichier';
  skExec:S^.Name:='Execution';
  skPause:S^.Name:='Pause';
  skTxBegin:S^.Name:='Transaction';
  skTxEnd:S^.Name:='Fin de transaction';
  skDns:S^.Name:='Resolution DNS';
  skOnce:S^.Name:='Controleur Une seule fois';
  skIf:S^.Name:='Controleur Si';
  skLoop:Begin
   S^.Name:='Controleur de boucle';
   S^.Size:=1;
  End;
  skWhile:S^.Name:='Controleur Tant que';
  skSimple:S^.Name:='Controleur simple';
  skCtlEnd:S^.Name:='Fin de controleur';
 End;
 Inc(StepCount);
 Steps[StepCount]:=S;
 Groups[GroupCount]^.LastStep:=StepCount;
 NewStep:=S;
End;

Function StepKindName(K:TStepKind):String;
Begin
 Case K of
  skHttp:StepKindName:='HTTP';
  skTcp:StepKindName:='TCP';
  skFile:StepKindName:='FILE';
  skExec:StepKindName:='EXEC';
  skPause:StepKindName:='PAUSE';
  skTxBegin:StepKindName:='TRANSACTION';
  skTxEnd:StepKindName:='ENDTRANSACTION';
  skDns:StepKindName:='DNS';
  skOnce:StepKindName:='ONCE';
  skIf:StepKindName:='IF';
  skLoop:StepKindName:='LOOP';
  skWhile:StepKindName:='WHILE';
  skSimple:StepKindName:='SIMPLE';
  skCtlEnd:StepKindName:='END';
  Else StepKindName:='?';
 End;
End;

 { Debut d'un bloc (transaction ou controleur logique) }
Function IsBlockBegin(K:TStepKind):Boolean;
Begin
 IsBlockBegin:=K in[skTxBegin,skOnce,skIf,skLoop,skWhile,skSimple];
End;

Function IsBlockEnd(K:TStepKind):Boolean;
Begin
 IsBlockEnd:=K in[skTxEnd,skCtlEnd];
End;

 { Est-ce un echantillonneur (produit un resultat) ? }
Function IsSampler(K:TStepKind):Boolean;
Begin
 IsSampler:=K in[skHttp,skTcp,skFile,skExec,skDns,skPause];
End;

 { Nom de section PMT de fin de bloc selon le debut correspondant }
Function EndSectionName(K:TStepKind):String;
Begin
 Case K of
  skTxBegin:EndSectionName:='ENDTRANSACTION';
  skOnce:EndSectionName:='ENDONCE';
  skIf:EndSectionName:='ENDIF';
  skLoop:EndSectionName:='ENDLOOP';
  skWhile:EndSectionName:='ENDWHILE';
  Else EndSectionName:='ENDSIMPLE';
 End;
End;

Function ListenerTypeName(K:Byte):String;
Begin
 Case K of
  lkAggregate:ListenerTypeName:='AGGREGATE';
  lkTree:ListenerTypeName:='TREE';
  lkGraph:ListenerTypeName:='GRAPH';
  lkWriter:ListenerTypeName:='WRITER';
  lkHtml:ListenerTypeName:='HTML';
  Else ListenerTypeName:='SUMMARY';
 End;
End;

Function ParseListenerType(Const V:String):Byte;
Var
 A:String;
Begin
 A:=UpStr(V);
 If(A='AGGREGATE')or(A='AGREGE')Then ParseListenerType:=lkAggregate Else
 If(A='TREE')or(A='ARBRE')or(A='RESULTSTREE')Then ParseListenerType:=lkTree Else
 If(A='GRAPH')or(A='GRAPHIQUE')Then ParseListenerType:=lkGraph Else
 If(A='WRITER')or(A='FILE')or(A='JTL')Then ParseListenerType:=lkWriter Else
 If(A='HTML')or(A='DASHBOARD')Then ParseListenerType:=lkHtml
                               Else ParseListenerType:=lkSummary;
End;

Function ListenerKindDesc(K:Byte):String;
Begin
 Case K of
  lkAggregate:ListenerKindDesc:='Rapport agrege';
  lkTree:ListenerKindDesc:='Arbre de resultats';
  lkGraph:ListenerKindDesc:='Graphique de resultats';
  lkWriter:ListenerKindDesc:='Ecriture des resultats (JTL)';
  lkHtml:ListenerKindDesc:='Tableau de bord HTML';
  Else ListenerKindDesc:='Rapport de synthese';
 End;
End;

 { Fichier du premier recepteur actif d'un type donne }
Function ListenerFile(K:Byte):String;
Var
 P:PItem;
Begin
 ListenerFile:='';
 P:=Listeners;
 While P<>NIL do Begin
  If(P^.Kind=K)and Not P^.Off and(PS(P^.B)<>'')Then Begin
   ListenerFile:=PS(P^.B);
   Exit;
  End;
  P:=P^.Next;
 End;
End;

Function HasListener(K:Byte):Boolean;
Var
 P:PItem;
Begin
 HasListener:=False;
 P:=Listeners;
 While P<>NIL do Begin
  If(P^.Kind=K)and Not P^.Off Then HasListener:=True;
  P:=P^.Next;
 End;
End;

 { Associe les debuts et fins de blocs d'un groupe (TxMatch), calcule les
   elements a ignorer (desactives ou dans un controleur desactive) et le
   niveau d'imbrication des boucles. Retourne le nombre d'erreurs. }
Function MatchBlocks(G:Integer;Verbose_:Boolean):Integer;
Var
 I,Depth,Err,LoopD,OffD:Integer;
 Stack:Array[1..32] of Integer;
 S,B:PStep;
Begin
 FillChar(Stack,SizeOf(Stack),0);
 Err:=0;
 Depth:=0;
 LoopD:=0;
 OffD:=0;
 For I:=Groups[G]^.FirstStep to Groups[G]^.LastStep do Begin
  S:=Steps[I];
  S^.Skip:=S^.Disabled or(OffD>0)or Groups[G]^.Disabled;
  If IsBlockEnd(S^.Kind)Then Begin
   If Depth=0 Then Begin
    If Verbose_ Then WriteLn('Erreur : fin de bloc sans debut dans "',Groups[G]^.Name,'".');
    Inc(Err);
    S^.TxMatch:=0;
   End
    Else
   Begin
    B:=Steps[Stack[Depth]];
    S^.TxMatch:=Stack[Depth];
    B^.TxMatch:=I;
    If B^.Kind=skTxBegin Then S^.Kind:=skTxEnd
                         Else S^.Kind:=skCtlEnd;
    S^.Name:=B^.Name;
    S^.Skip:=B^.Skip;
    If B^.Disabled and(OffD>0)Then Dec(OffD);
    If B^.Kind=skLoop Then Dec(LoopD);
    Dec(Depth);
   End;
  End
   Else
  If IsBlockBegin(S^.Kind)Then Begin
   S^.TxMatch:=0;
   If Depth<32 Then Begin
    Inc(Depth);
    Stack[Depth]:=I;
   End;
   If S^.Disabled Then Inc(OffD);
   If S^.Kind=skLoop Then Begin
    If LoopD<0 Then LoopD:=0;
    If LoopD>7 Then S^.Depth:=7
               Else S^.Depth:=LoopD;
    Inc(LoopD);
   End;
  End;
 End;
 If Depth>0 Then Begin
  If Verbose_ Then WriteLn('Erreur : bloc (transaction ou controleur) non termine dans "',Groups[G]^.Name,'".');
  Inc(Err);
 End;
 MatchBlocks:=Err;
End;

 { Conversion d'une expression reguliere simple de la forme
   gauche(.+?)droite en bornes gauche/droite }
Procedure RegexToBoundary(Re:String;Var L,R:String);
Var
 I,P1,P2,Depth:Integer;

 Function UnRe(Const S:String):String;
 Var
  J:Integer;
  T:String;
 Begin
  T:='';
  J:=1;
  While J<=Length(S)do Begin
   If(S[J]='\')and(J<Length(S))Then Begin
    Inc(J);
    Case S[J]of
     'n':T:=T+#10;
     'r':T:=T+#13;
     't':T:=T+#9;
     's':T:=T+' ';
     Else T:=T+S[J];
    End;
   End
    Else
   If Not(S[J]in['^','$'])Then T:=T+S[J];
   Inc(J);
  End;
  UnRe:=T;
 End;

Begin
 P1:=0;
 P2:=0;
 I:=1;
 While I<=Length(Re)do Begin
  If Re[I]='\'Then Inc(I) Else
  If Re[I]='('Then Begin
   P1:=I;
   Break;
  End;
  Inc(I);
 End;
 If P1=0 Then Begin
  L:=UnRe(Re);
  R:='';
  Exit;
 End;
 Depth:=0;
 I:=P1;
 While I<=Length(Re)do Begin
  If Re[I]='\'Then Inc(I) Else
  If Re[I]='('Then Inc(Depth) Else
  If Re[I]=')'Then Begin
   Dec(Depth);
   If Depth=0 Then Begin
    P2:=I;
    Break;
   End;
  End;
  Inc(I);
 End;
 L:=UnRe(Copy(Re,1,P1-1));
 If P2>0 Then R:=UnRe(Copy(Re,P2+1,255))
         Else R:='';
End;

 { Cles communes a tous les echantillonneurs (assertions, extracteurs,
   controleurs). Retourne False si la cle n'est pas reconnue. }
Function ApplyCommonKey(S:PStep;Const Key,Value:String):Boolean;
Var
 A,B,C,D,E:String;
Begin
 ApplyCommonKey:=True;
 If(Key='NAME')or(Key='LABEL')or(Key='NOM')Then S^.Name:=Copy(Value,1,80) Else
 If Key='ONCE'Then S^.Once:=StrToBool(Value,False) Else
 If(Key='IF')or(Key='CONDITION')Then SetPStr(S^.Cond,Value) Else
 If(Key='THINK')or(Key='THINKTIME')Then S^.Think:=StrToLong(Value,0) Else
 If Key='TIMEOUT'Then S^.Timeout:=StrToLong(Value,0) Else
 If Key='TIMER'Then Begin
  A:=UpStr(Value);
  If(A='CONSTANT')or(A='CONSTANTE')Then S^.TimerKind:=tkConstant Else
  If(A='UNIFORM')or(A='UNIFORME')or(A='RANDOM')Then S^.TimerKind:=tkUniform Else
  If(A='GAUSSIAN')or(A='GAUSSIEN')Then S^.TimerKind:=tkGaussian
                                  Else S^.TimerKind:=tkNone;
 End
  Else
 If Key='TIMERDELAY'Then Begin
  S^.TimerDelay:=StrToLong(Value,0);
  If S^.TimerKind=tkNone Then S^.TimerKind:=tkConstant;
 End
  Else
 If Key='TIMERRANGE'Then S^.TimerRange:=StrToLong(Value,0) Else
 If(Key='ASSERT_CODE')or(Key='ASSERT_RESPONSECODE')Then AddItem(S^.Asserts,akCodeIs,Value,'','','',0) Else
 If Key='ASSERT_NOTCODE'Then AddItem(S^.Asserts,akCodeIsNot,Value,'','','',0) Else
 If(Key='ASSERT_CONTAINS')or(Key='ASSERT_TEXT')Then AddItem(S^.Asserts,akBodyContains,Value,'','','',0) Else
 If Key='ASSERT_NOTCONTAINS'Then AddItem(S^.Asserts,akBodyNotContains,Value,'','','',0) Else
 If Key='ASSERT_EQUALS'Then AddItem(S^.Asserts,akBodyEquals,Value,'','','',0) Else
 If Key='ASSERT_NOTEQUALS'Then AddItem(S^.Asserts,akBodyNotEquals,Value,'','','',0) Else
 If Key='ASSERT_HEADER'Then AddItem(S^.Asserts,akHeaderContains,Value,'','','',0) Else
 If Key='ASSERT_NOTHEADER'Then AddItem(S^.Asserts,akHeaderNotContains,Value,'','','',0) Else
 If(Key='ASSERT_DURATION')or(Key='ASSERT_MAXTIME')Then
  AddItem(S^.Asserts,akMaxDuration,'','','','',StrToLong(Value,0)) Else
 If(Key='ASSERT_SIZE')or(Key='ASSERT_MINSIZE')Then
  AddItem(S^.Asserts,akMinSize,'','','','',StrToLong(Value,0)) Else
 If Key='ASSERT_MAXSIZE'Then AddItem(S^.Asserts,akMaxSize,'','','','',StrToLong(Value,0)) Else
 If(Key='EXTRACT')or(Key='EXTRACT_BOUNDARY')Then Begin
  A:=FieldOf(Value,'|',1);
  B:=FieldOf(Value,'|',2);
  C:=FieldOf(Value,'|',3);
  D:=FieldOf(Value,'|',4);
  E:=FieldOf(Value,'|',5);
  AddItem(S^.Extracts,xkBoundary,A,B,C,E,StrToLong(D,1));
 End
  Else
 If Key='EXTRACT_REGEX'Then Begin
  A:=FieldOf(Value,'|',1);
  RegexToBoundary(FieldOf(Value,'|',2),B,C);
  D:=FieldOf(Value,'|',3);
  E:=FieldOf(Value,'|',4);
  AddItem(S^.Extracts,xkBoundary,A,B,C,E,StrToLong(D,1));
 End
  Else
 If Key='EXTRACT_JSON'Then Begin
  A:=FieldOf(Value,'|',1);
  B:=FieldOf(Value,'|',2);
  While(B<>'')and(B[1]in['$','.'])do Delete(B,1,1);
  While Pos('.',B)>0 do Delete(B,1,Pos('.',B));
  AddItem(S^.Extracts,xkJson,A,B,'',FieldOf(Value,'|',3),1);
 End
  Else
 If Key='EXTRACT_HEADER'Then
  AddItem(S^.Extracts,xkHeader,FieldOf(Value,'|',1),FieldOf(Value,'|',2),'',
          FieldOf(Value,'|',3),1)
  Else
 ApplyCommonKey:=False;
End;

Function ApplyStepKey(S:PStep;Const Key,Value:String):Boolean;
Var
 A,B:String;
Begin
 ApplyStepKey:=True;
 If ApplyCommonKey(S,Key,Value)Then Exit;
 Case S^.Kind of
  skHttp:Begin
   If Key='METHOD'Then S^.Method:=UpStr(Copy(Value,1,12)) Else
   If(Key='URL')or(Key='PATH')Then SetPStr(S^.Url,Value) Else
   If Key='HEADER'Then AddItem(S^.Headers,ikHeader,Value,'','','',0) Else
   If Key='BODY'Then SetPStr(S^.Body,Value) Else
   If Key='BODYFILE'Then SetPStr(S^.BodyFile,Value) Else
   If Key='PARAM'Then Begin
    SplitAt(Value,'=',A,B);
    AddItem(S^.ParamList,ikParam,A,B,'','',0);
   End
    Else
   If Key='CONNECTTIMEOUT'Then S^.ConnTimeout:=StrToLong(Value,0) Else
   If(Key='FOLLOW')or(Key='FOLLOWREDIRECTS')Then S^.Follow:=StrToBool(Value,True) Else
   If Key='KEEPALIVE'Then S^.KeepAlive:=StrToBool(Value,True)
    Else ApplyStepKey:=False;
  End;
  skTcp:Begin
   If(Key='HOST')or(Key='SERVER')Then SetPStr(S^.Url,Value) Else
   If Key='PORT'Then SetPStr(S^.Url,PS(S^.Url)+':'+Value) Else
   If(Key='SEND')or(Key='REQUEST')or(Key='DATA')Then SetPStr(S^.Params,Value) Else
   If Key='EXPECT'Then SetPStr(S^.Expect,Value) Else
   If Key='READ'Then S^.ReadResp:=StrToBool(Value,True) Else
   If Key='CONNECTTIMEOUT'Then S^.ConnTimeout:=StrToLong(Value,0)
    Else ApplyStepKey:=False;
  End;
  skFile:Begin
   If(Key='PATH')or(Key='FILE')or(Key='FICHIER')Then SetPStr(S^.Url,Value) Else
   If Key='MODE'Then SetPStr(S^.Expect,UpStr(Value)) Else
   If(Key='SIZE')or(Key='TAILLE')Then S^.Size:=StrToLong(Value,0)
    Else ApplyStepKey:=False;
  End;
  skExec:Begin
   If(Key='PROGRAM')or(Key='COMMAND')or(Key='PROGRAMME')Then SetPStr(S^.Url,Value) Else
   If(Key='PARAMS')or(Key='ARGS')or(Key='ARGUMENTS')Then SetPStr(S^.Params,Value) Else
   If(Key='EXITCODE')or(Key='RETURNCODE')Then Begin
    If UpStr(Value)='ANY'Then S^.ExitCode:=-1
                         Else S^.ExitCode:=StrToLong(Value,0);
   End
    Else ApplyStepKey:=False;
  End;
  skDns:Begin
   If(Key='HOST')or(Key='SERVER')Then SetPStr(S^.Url,Value)
                                 Else ApplyStepKey:=False;
  End;
  skPause:Begin
   If(Key='DURATION')or(Key='DELAY')or(Key='DUREE')Then S^.Size:=StrToLong(Value,0)
                                                   Else ApplyStepKey:=False;
  End;
  skLoop:Begin
   If(Key='COUNT')or(Key='LOOPS')or(Key='ITERATIONS')Then Begin
    If(UpStr(Value)='INFINITE')or(UpStr(Value)='FOREVER')Then S^.Size:=-1
                                                         Else S^.Size:=StrToLong(Value,1);
   End
    Else ApplyStepKey:=False;
  End;
  Else ApplyStepKey:=False;
 End;
End;

Function ParseTimerKind(Const V:String):Byte;
Var
 A:String;
Begin
 A:=UpStr(V);
 If(A='CONSTANT')or(A='CONSTANTE')Then ParseTimerKind:=tkConstant Else
 If(A='UNIFORM')or(A='UNIFORME')or(A='RANDOM')Then ParseTimerKind:=tkUniform Else
 If(A='GAUSSIAN')or(A='GAUSSIEN')Then ParseTimerKind:=tkGaussian
                                 Else ParseTimerKind:=tkNone;
End;

Function ApplyGroupKey(G:PGroup;Const Key,Value:String):Boolean;
Var
 A:String;
Begin
 ApplyGroupKey:=True;
 If(Key='NAME')or(Key='NOM')Then G^.Name:=Copy(Value,1,80) Else
 If(Key='THREADS')or(Key='USERS')or(Key='UNITES')Then G^.Threads:=StrToLong(Value,1) Else
 If(Key='RAMPUP')or(Key='RAMP')Then G^.RampUp:=StrToLong(Value,0) Else
 If(Key='LOOPS')or(Key='COUNT')or(Key='ITERATIONS')Then Begin
  If(UpStr(Value)='INFINITE')or(UpStr(Value)='FOREVER')Then G^.Loops:=-1
                                                       Else G^.Loops:=StrToLong(Value,1);
 End
  Else
 If(Key='DURATION')or(Key='DUREE')Then G^.Duration:=StrToLong(Value,0) Else
 If(Key='DELAY')or(Key='DELAI')Then G^.Delay:=StrToLong(Value,0) Else
 If Key='ONERROR'Then Begin
  A:=UpStr(Value);
  If(A='STOPTHREAD')or(A='STOP_THREAD')Then G^.OnError:=oeStopThread Else
  If(A='STOPTEST')or(A='STOP_TEST')or(A='STOPTESTNOW')Then G^.OnError:=oeStopTest Else
  If(A='NEXTLOOP')or(A='STARTNEXTLOOP')Then G^.OnError:=oeNextLoop
                                       Else G^.OnError:=oeContinue;
 End
  Else
 If Key='TIMER'Then G^.TimerKind:=ParseTimerKind(Value) Else
 If(Key='TIMERDELAY')or(Key='THINKTIME')Then Begin
  G^.TimerDelay:=StrToLong(Value,0);
  If G^.TimerKind=tkNone Then G^.TimerKind:=tkConstant;
 End
  Else
 If Key='TIMERRANGE'Then G^.TimerRange:=StrToLong(Value,0) Else
 If Key='THROUGHPUT'Then G^.Throughput:=StrToRealDef(Value,0) Else
 If Key='HEADER'Then AddItem(G^.Headers,ikHeader,Value,'','','',0) Else
 If(Key='ASSERT_CODE')or(Key='ASSERT_RESPONSECODE')Then AddItem(G^.Asserts,akCodeIs,Value,'','','',0) Else
 If Key='ASSERT_NOTCODE'Then AddItem(G^.Asserts,akCodeIsNot,Value,'','','',0) Else
 If(Key='ASSERT_CONTAINS')or(Key='ASSERT_TEXT')Then AddItem(G^.Asserts,akBodyContains,Value,'','','',0) Else
 If Key='ASSERT_NOTCONTAINS'Then AddItem(G^.Asserts,akBodyNotContains,Value,'','','',0) Else
 If Key='ASSERT_EQUALS'Then AddItem(G^.Asserts,akBodyEquals,Value,'','','',0) Else
 If Key='ASSERT_NOTEQUALS'Then AddItem(G^.Asserts,akBodyNotEquals,Value,'','','',0) Else
 If Key='ASSERT_HEADER'Then AddItem(G^.Asserts,akHeaderContains,Value,'','','',0) Else
 If Key='ASSERT_NOTHEADER'Then AddItem(G^.Asserts,akHeaderNotContains,Value,'','','',0) Else
 If(Key='ASSERT_DURATION')or(Key='ASSERT_MAXTIME')Then
  AddItem(G^.Asserts,akMaxDuration,'','','','',StrToLong(Value,0)) Else
 If(Key='ASSERT_SIZE')or(Key='ASSERT_MINSIZE')Then
  AddItem(G^.Asserts,akMinSize,'','','','',StrToLong(Value,0)) Else
 If Key='ASSERT_MAXSIZE'Then AddItem(G^.Asserts,akMaxSize,'','','','',StrToLong(Value,0))
  Else ApplyGroupKey:=False;
End;

Procedure ParseHostPort(Const S:String;Var Host:String;Var Port:Word;DefPort:Word);
Var
 P:Integer;
Begin
 P:=Pos(':',S);
 If P>0 Then Begin
  Host:=Copy(S,1,P-1);
  Port:=StrToLong(Copy(S,P+1,255),DefPort);
 End
  Else
 Begin
  Host:=S;
  Port:=DefPort;
 End;
End;

Function ApplyPlanKey(Const Key,Value:String):Boolean;
Var
 A,B:String;
Begin
 ApplyPlanKey:=True;
 If(Key='NAME')or(Key='NOM')Then PlanName:=Value Else
 If(Key='COMMENT')or(Key='DESCRIPTION')Then PlanComment:=Value Else
 If(Key='VAR')or(Key='VARIABLE')Then Begin
  SplitAt(Value,'=',A,B);
  SetGlobalVar(Trim(A),B);
 End
  Else
 If Key='HEADER'Then AddItem(GlobalHeaders,ikHeader,Value,'','','',0) Else
 If Key='PROXY'Then ParseHostPort(Value,ProxyHost,ProxyPort,8080) Else
 If Key='COOKIES'Then UseCookies:=StrToBool(Value,True) Else
 If Key='KEEPALIVE'Then UseKeepAlive:=StrToBool(Value,True) Else
 If Key='TIMEOUT'Then DefTimeout:=StrToLong(Value,30000) Else
 If Key='CONNECTTIMEOUT'Then DefConnTimeout:=StrToLong(Value,10000) Else
 If Key='USERAGENT'Then UserAgent:=Copy(Value,1,100) Else
 If(Key='BASEURL')or(Key='DEFAULTURL')Then BaseUrl:=Value Else
 If(Key='SERIAL')or(Key='CONSECUTIVE')Then SerialGroups:=StrToBool(Value,False) Else
 If(Key='APDEX_T')or(Key='APDEX_SATISFIED')Then ApdexT:=StrToLong(Value,500) Else
 If(Key='APDEX_F')or(Key='APDEX_TOLERATED')Then ApdexF:=StrToLong(Value,1500)
  Else ApplyPlanKey:=False;
End;

Function ApplyCsvKey(C:PCsv;Const Key,Value:String):Boolean;
Begin
 ApplyCsvKey:=True;
 If(Key='FILE')or(Key='FILENAME')or(Key='FICHIER')Then C^.FileName:=Value Else
 If(Key='VARS')or(Key='VARIABLES')or(Key='NAMES')Then C^.Names:=Value Else
 If(Key='DELIMITER')or(Key='DELIM')Then Begin
  If UpStr(Value)='\T'Then C^.Delim:=#9 Else
  If Value<>''Then C^.Delim:=Value[1];
 End
  Else
 If Key='RECYCLE'Then C^.Recycle:=StrToBool(Value,True) Else
 If Key='STOPTHREAD'Then C^.StopThread:=StrToBool(Value,False)
  Else ApplyCsvKey:=False;
End;

Function NewCsv:PCsv;
Var
 C,Q:PCsv;
Begin
 New(C);
 FillChar(C^,SizeOf(TCsv),0);
 C^.Delim:=',';
 C^.Recycle:=True;
 C^.StopThread:=False;
 C^.Group:=GroupCount;
 C^.IsOpen:=False;
 C^.Next:=NIL;
 If CsvList=NIL Then CsvList:=C
  Else
 Begin
  Q:=CsvList;
  While Q^.Next<>NIL do Q:=Q^.Next;
  Q^.Next:=C;
 End;
 NewCsv:=C;
End;

{ ====================================================================
  Lecture d'un plan de test au format PMT
  ==================================================================== }

Function LoadPlanPMT(Const FileName:String):Boolean;
Var
 F:Text;
 Line,Sec,Key,Value:String;
 LineNo,P,Warn:LongInt;
 CurStep:PStep;
 CurCsv:PCsv;
 CurLst:PItem;
 Ok,Off,KeyOff:Boolean;
Begin
 LoadPlanPMT:=False;
 Assign(F,FileName);
 {$I-}Reset(F);{$I+}
 If IOResult<>0 Then Begin
  WriteLn('Impossible d''ouvrir le plan de test ',FileName);
  Exit;
 End;
 Sec:='PLAN';
 CurStep:=NIL;
 CurCsv:=NIL;
 LineNo:=0;
 Warn:=0;
 While Not EOF(F)do Begin
  ReadLn(F,Line);
  Inc(LineNo);
  Line:=Trim(Line);
  If(Line='')or(Line[1]in[';','#'])or(Copy(Line,1,2)='//')Then Continue;
  If Line[1]='['Then Begin
   P:=Pos(']',Line);
   If P=0 Then P:=Length(Line)+1;
   Sec:=UpStr(Trim(Copy(Line,2,P-2)));
   CurStep:=NIL;
   CurCsv:=NIL;
   CurLst:=NIL;
    { [-SECTION] : element desactive }
   Off:=(Sec<>'')and(Sec[1]='-');
   If Off Then Sec:=Trim(Copy(Sec,2,255));
   If(Sec='PLAN')or(Sec='TESTPLAN')Then Sec:='PLAN' Else
   If(Sec='VARIABLES')or(Sec='VARS')Then Sec:='VARS' Else
   If(Sec='THREADGROUP')or(Sec='GROUP')or(Sec='GROUPE')Then Begin
    If NewGroup('Groupe d''unites '+IStr(GroupCount+1))=0 Then Break;
    Groups[GroupCount]^.Disabled:=Off;
    Sec:='GROUP';
   End
    Else
   If(Sec='HTTP')or(Sec='REQUEST')or(Sec='HTTPREQUEST')Then CurStep:=NewStep(skHttp) Else
   If Sec='TCP'Then CurStep:=NewStep(skTcp) Else
   If(Sec='FILE')or(Sec='FICHIER')Then CurStep:=NewStep(skFile) Else
   If(Sec='EXEC')or(Sec='PROCESS')Then CurStep:=NewStep(skExec) Else
   If Sec='DNS'Then CurStep:=NewStep(skDns) Else
   If Sec='PAUSE'Then CurStep:=NewStep(skPause) Else
   If Sec='TRANSACTION'Then CurStep:=NewStep(skTxBegin) Else
   If(Sec='ONCE')or(Sec='ONCEONLY')Then CurStep:=NewStep(skOnce) Else
   If(Sec='IF')or(Sec='SI')Then CurStep:=NewStep(skIf) Else
   If(Sec='LOOP')or(Sec='BOUCLE')Then CurStep:=NewStep(skLoop) Else
   If(Sec='WHILE')or(Sec='TANTQUE')Then CurStep:=NewStep(skWhile) Else
   If(Sec='SIMPLE')or(Sec='CONTROLLER')Then CurStep:=NewStep(skSimple) Else
   If(Sec='ENDTRANSACTION')or(Sec='/TRANSACTION')Then CurStep:=NewStep(skTxEnd) Else
   If(Sec='END')or(Sec='ENDONCE')or(Sec='ENDIF')or(Sec='ENDLOOP')or(Sec='ENDWHILE')or
     (Sec='ENDSIMPLE')or(Sec='ENDCONTROLLER')Then CurStep:=NewStep(skCtlEnd) Else
   If(Sec='CSV')or(Sec='CSVDATASET')Then CurCsv:=NewCsv Else
   If(Sec='LISTENER')or(Sec='RECEPTEUR')Then CurLst:=AddItem(Listeners,lkSummary,'Rapport de synthese','','','',0)
    Else
   Begin
    WriteLn(FileName,'(',LineNo,') : section inconnue [',Sec,']');
    Inc(Warn);
   End;
   If Off Then Begin
    If CurStep<>NIL Then CurStep^.Disabled:=True;
    If CurCsv<>NIL Then CurCsv^.Disabled:=True;
    If CurLst<>NIL Then CurLst^.Off:=True;
   End;
   Continue;
  End;
  P:=Pos('=',Line);
  If P=0 Then Begin
   WriteLn(FileName,'(',LineNo,') : ligne ignoree (cle=valeur attendu)');
   Inc(Warn);
   Continue;
  End;
  Key:=UpStr(Trim(Copy(Line,1,P-1)));
  Value:=Trim(Copy(Line,P+1,255));
  If(Length(Value)>=2)and(Value[1]='"')and(Value[Length(Value)]='"')Then
   Value:=Copy(Value,2,Length(Value)-2);
  Ok:=True;
   { -CLE=valeur : element (en-tete, assertion, minuterie...) desactive }
  KeyOff:=(Key<>'')and(Key[1]='-');
  If KeyOff Then Key:=Copy(Key,2,255);
  LastItem:=NIL;
   { Cle desactivee du plan (valeurs par defaut, variables...) : ignoree }
  If KeyOff and(Sec='PLAN')and(Key<>'HEADER')Then Begin
   If Key='COOKIES'Then UseCookies:=False;
   Continue;
  End;
  If Sec='VARS'Then SetGlobalVar(Key,Value) Else
  If Sec='PLAN'Then Ok:=ApplyPlanKey(Key,Value) Else
  If Sec='GROUP'Then Ok:=ApplyGroupKey(Groups[GroupCount],Key,Value) Else
  If CurCsv<>NIL Then Ok:=ApplyCsvKey(CurCsv,Key,Value) Else
  If CurLst<>NIL Then Begin
   If(Key='NAME')or(Key='NOM')Then SetPStr(CurLst^.A,Value) Else
   If Key='TYPE'Then CurLst^.Kind:=ParseListenerType(Value) Else
   If(Key='FILE')or(Key='FICHIER')Then SetPStr(CurLst^.B,Value)
                                  Else Ok:=False;
  End
   Else
  If CurStep<>NIL Then Ok:=ApplyStepKey(CurStep,Key,Value)
                  Else Ok:=False;
  If Ok and KeyOff Then Begin
   If LastItem<>NIL Then LastItem^.Off:=True Else
   If Key='TIMER'Then Begin
    If Sec='GROUP'Then Groups[GroupCount]^.TimerKind:=Groups[GroupCount]^.TimerKind or tkOff Else
    If CurStep<>NIL Then CurStep^.TimerKind:=CurStep^.TimerKind or tkOff;
   End
    Else
   If(Key='THROUGHPUT')and(Sec='GROUP')Then
    Groups[GroupCount]^.Throughput:=-Abs(Groups[GroupCount]^.Throughput);
  End;
  If Not Ok Then Begin
   WriteLn(FileName,'(',LineNo,') : cle inconnue ',Key);
   Inc(Warn);
  End;
 End;
 Close(F);
 PlanFile:=FileName;
 PlanLoaded:=True;
 LoadPlanPMT:=True;
End;

{ ====================================================================
  Validation et preparation du plan
  ==================================================================== }

Function HasBodyAssert(L:PItem):Boolean;
Begin
 HasBodyAssert:=False;
 While L<>NIL do Begin
  If(L^.Kind in[akBodyContains,akBodyNotContains,akBodyEquals,akBodyNotEquals,
                xkBoundary,xkJson])and Not L^.Off Then Begin
   HasBodyAssert:=True;
   Exit;
  End;
  L:=L^.Next;
 End;
End;

Function LoadBodyFile(S:PStep):Boolean;
Var
 F:File;
 Size:LongInt;
 Got:{$IFDEF FPC}LongInt{$ELSE}Word{$ENDIF};
Begin
 LoadBodyFile:=False;
 Assign(F,PS(S^.BodyFile));
 {$I-}Reset(F,1);{$I+}
 If IOResult<>0 Then Exit;
 Size:=FileSize(F);
 {$IFNDEF FPC}
  If Size>60000 Then Size:=60000;
 {$ENDIF}
 GetMem(S^.BodyData,Size+1);
 BlockRead(F,S^.BodyData^,Size,Got);
 S^.BodyLen:=Got;
 Close(F);
 LoadBodyFile:=True;
End;

 { Verifie le plan et prepare les correspondances de transactions.
   Retourne le nombre d'erreurs. }
Function ValidatePlan:Integer;
Var
 G,I,Err,Active,Samplers:Integer;
 S:PStep;
Begin
 Err:=0;
 If GroupCount=0 Then Begin
  WriteLn('Erreur : le plan ne contient aucun groupe d''unites.');
  ValidatePlan:=1;
  Exit;
 End;
 Active:=0;
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  If Threads<1 Then Threads:=1;
  If Threads>MaxVU Then Begin
   WriteLn('Groupe "',Name,'" : nombre d''unites limite a ',MaxVU);
   Threads:=MaxVU;
  End;
  Inc(Err,MatchBlocks(G,True));
  If Disabled Then Continue;
  Inc(Active);
  If(Loops<0)and(Duration<=0)Then
   WriteLn('Avertissement : le groupe "',Name,'" boucle indefiniment (arret manuel requis).');
  Samplers:=0;
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   If S^.Kind=skOnce Then S^.Once:=True;
   If S^.Skip Then Continue;
   If S^.Kind in[skHttp,skTcp,skFile,skExec,skDns,skPause]Then Inc(Samplers);
   If(S^.Kind in[skHttp,skTcp,skFile,skExec,skDns])and(PS(S^.Url)='')Then Begin
    WriteLn('Erreur : l''element "',S^.Name,'" (',StepKindName(S^.Kind),') n''a pas de cible.');
    Inc(Err);
   End;
   S^.NeedBody:=HasBodyAssert(S^.Asserts)or HasBodyAssert(S^.Extracts)or
                HasBodyAssert(Groups[G]^.Asserts)or(S^.Kind=skTcp)or ForceBody;
   If(S^.Kind=skHttp)and(PS(S^.BodyFile)<>'')and(S^.BodyData=NIL)Then Begin
    If Not LoadBodyFile(S)Then Begin
     WriteLn('Erreur : impossible de lire le fichier de corps ',PS(S^.BodyFile));
     Inc(Err);
    End;
   End;
  End;
  If Samplers=0 Then Begin
   WriteLn('Erreur : le groupe "',Name,'" ne contient aucun echantillonneur actif.');
   Inc(Err);
  End;
 End;
 If Active=0 Then Begin
  WriteLn('Erreur : tous les groupes d''unites sont desactives.');
  Inc(Err);
 End;
 ValidatePlan:=Err;
End;

{ ====================================================================
  Affichage du plan de test
  ==================================================================== }

Function TimerDesc(K:Byte;D,R:LongInt):String;
Var
 T:String;
Begin
 Case K and $7F of
  tkConstant:T:='constante '+IStr(D)+' ms';
  tkUniform:T:='aleatoire uniforme '+IStr(D)+' ms + 0..'+IStr(R)+' ms';
  tkGaussian:T:='gaussienne '+IStr(D)+' ms, ecart '+IStr(R)+' ms';
  Else T:='aucune';
 End;
 If(K and tkOff)<>0 Then T:=T+' (desactivee)';
 TimerDesc:=T;
End;

Function AssertDesc(P:PItem):String;
Begin
 Case P^.Kind of
  akBodyContains:AssertDesc:='le corps contient "'+PS(P^.A)+'"';
  akBodyNotContains:AssertDesc:='le corps ne contient pas "'+PS(P^.A)+'"';
  akBodyEquals:AssertDesc:='le corps egale "'+PS(P^.A)+'"';
  akBodyNotEquals:AssertDesc:='le corps differe de "'+PS(P^.A)+'"';
  akHeaderContains:AssertDesc:='les en-tetes contiennent "'+PS(P^.A)+'"';
  akHeaderNotContains:AssertDesc:='les en-tetes ne contiennent pas "'+PS(P^.A)+'"';
  akCodeIs:AssertDesc:='code de reponse = '+PS(P^.A);
  akCodeIsNot:AssertDesc:='code de reponse <> '+PS(P^.A);
  akMaxDuration:AssertDesc:='duree <= '+IStr(P^.N)+' ms';
  akMinSize:AssertDesc:='taille >= '+IStr(P^.N)+' octets';
  akMaxSize:AssertDesc:='taille <= '+IStr(P^.N)+' octets';
  xkBoundary:AssertDesc:='extraire ${'+PS(P^.A)+'} entre "'+PS(P^.B)+'" et "'+PS(P^.C)+'"';
  xkJson:AssertDesc:='extraire ${'+PS(P^.A)+'} du champ JSON "'+PS(P^.B)+'"';
  xkHeader:AssertDesc:='extraire ${'+PS(P^.A)+'} de l''en-tete "'+PS(P^.B)+'"';
  Else AssertDesc:='?';
 End;
End;

Procedure PrintPlan;
Var
 G,I,Indent:Integer;
 S:PStep;
 P:PItem;
 C:PCsv;
 Pad,Pfx:String;
Begin
 WriteLn('Plan de test : ',PlanName);
 If PlanComment<>''Then WriteLn('  ',PlanComment);
 If PlanFile<>''Then WriteLn('  Fichier : ',PlanFile);
 If BaseUrl<>''Then WriteLn('  URL par defaut : ',BaseUrl);
 If ProxyHost<>''Then WriteLn('  Mandataire : ',ProxyHost,':',ProxyPort);
 WriteLn('  Temoins : ',BoolStr(UseCookies),'  Keep-alive : ',BoolStr(UseKeepAlive),
         '  Delai : ',DefTimeout,' ms  Groupes consecutifs : ',BoolStr(SerialGroups));
 For I:=1 to VarCount do If VarUser[I]Then WriteLn('  Variable ${',VarNames[I],'} = ',PS(VarDefs[I]));
 P:=GlobalHeaders;
 While P<>NIL do Begin
  WriteLn('  En-tete : ',PS(P^.A));
  P:=P^.Next;
 End;
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  WriteLn;
  Write('  Groupe ',G,' : ',Name,' - ',Threads,' unite(s), montee ',RampUp,' s, ');
  If Loops<0 Then Write('iterations infinies')
             Else Write(Loops,' iteration(s)');
  If Duration>0 Then Write(', duree ',Duration,' s');
  If Delay>0 Then Write(', delai ',Delay,' s');
  If Disabled Then Write(' (desactive)');
  WriteLn;
  If TimerKind<>tkNone Then WriteLn('    Minuterie : ',TimerDesc(TimerKind,TimerDelay,TimerRange));
  If Throughput>0 Then WriteLn('    Debit constant : ',RStr(Throughput,1),' echantillons/minute');
  Case OnError of
   oeStopThread:WriteLn('    En cas d''erreur : arreter l''unite');
   oeStopTest:WriteLn('    En cas d''erreur : arreter le test');
   oeNextLoop:WriteLn('    En cas d''erreur : iteration suivante');
  End;
  P:=Headers;
  While P<>NIL do Begin
   WriteLn('    En-tete : ',PS(P^.A));
   P:=P^.Next;
  End;
  P:=Asserts;
  While P<>NIL do Begin
   WriteLn('    Assertion : ',AssertDesc(P));
   P:=P^.Next;
  End;
  C:=CsvList;
  While C<>NIL do Begin
   If(C^.Group=0)or(C^.Group=G)Then
    WriteLn('    Donnees CSV : ',C^.FileName,' -> ',C^.Names);
   C:=C^.Next;
  End;
  Indent:=4;
  MatchBlocks(G,False);
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   If IsBlockEnd(S^.Kind)Then Begin
    Dec(Indent,2);
    If Indent<4 Then Indent:=4;
   End;
   Pad:=PadR('',Indent);
   Pfx:=Pad;
   If S^.Disabled Then Pfx:=Pad+'(desactive) ';
   Case S^.Kind of
    skHttp:WriteLn(Pfx,'[HTTP] ',S^.Name,' : ',S^.Method,' ',PS(S^.Url));
    skTcp:WriteLn(Pfx,'[TCP] ',S^.Name,' : ',PS(S^.Url));
    skFile:WriteLn(Pfx,'[FILE] ',S^.Name,' : ',PS(S^.Expect),' ',PS(S^.Url));
    skExec:WriteLn(Pfx,'[EXEC] ',S^.Name,' : ',PS(S^.Url),' ',PS(S^.Params));
    skDns:WriteLn(Pfx,'[DNS] ',S^.Name,' : ',PS(S^.Url));
    skPause:WriteLn(Pfx,'[PAUSE] ',S^.Size,' ms');
    skTxBegin:WriteLn(Pfx,'[TRANSACTION] ',S^.Name);
    skTxEnd,skCtlEnd:WriteLn(Pfx,'[FIN] ',S^.Name);
    skOnce:WriteLn(Pfx,'[UNE SEULE FOIS] ',S^.Name);
    skIf:WriteLn(Pfx,'[SI] ',S^.Name,' : ',PS(S^.Cond));
    skLoop:If S^.Size<0 Then WriteLn(Pfx,'[BOUCLE] ',S^.Name,' : infinie')
                        Else WriteLn(Pfx,'[BOUCLE] ',S^.Name,' : ',S^.Size,' fois');
    skWhile:WriteLn(Pfx,'[TANT QUE] ',S^.Name,' : ',PS(S^.Cond));
    skSimple:WriteLn(Pfx,'[CONTROLEUR] ',S^.Name);
   End;
   If IsBlockBegin(S^.Kind)Then Inc(Indent,2);
   If S^.Once and(S^.Kind<>skOnce)Then WriteLn(Pad,'    (une seule fois par unite)');
   If(PS(S^.Cond)<>'')and Not(S^.Kind in[skIf,skWhile])Then WriteLn(Pad,'    Condition : ',PS(S^.Cond));
   If S^.TimerKind<>tkNone Then
    WriteLn(Pad,'    Minuterie : ',TimerDesc(S^.TimerKind,S^.TimerDelay,S^.TimerRange));
   P:=S^.Headers;
   While P<>NIL do Begin
    WriteLn(Pad,'    En-tete : ',PS(P^.A));
    P:=P^.Next;
   End;
   P:=S^.ParamList;
   While P<>NIL do Begin
    WriteLn(Pad,'    Parametre : ',PS(P^.A),'=',PS(P^.B));
    P:=P^.Next;
   End;
   If PS(S^.Body)<>''Then WriteLn(Pad,'    Corps : ',PS(S^.Body));
   If PS(S^.BodyFile)<>''Then WriteLn(Pad,'    Corps : fichier ',PS(S^.BodyFile));
   If(S^.Kind=skTcp)and(PS(S^.Params)<>'')Then WriteLn(Pad,'    Envoi : ',PS(S^.Params));
   P:=S^.Asserts;
   While P<>NIL do Begin
    WriteLn(Pad,'    Assertion : ',AssertDesc(P));
    P:=P^.Next;
   End;
   P:=S^.Extracts;
   While P<>NIL do Begin
    WriteLn(Pad,'    Extracteur : ',AssertDesc(P));
    P:=P^.Next;
   End;
   If S^.Think>0 Then WriteLn(Pad,'    Reflexion apres : ',S^.Think,' ms');
  End;
 End;
 P:=Listeners;
 If P<>NIL Then WriteLn;
 While P<>NIL do Begin
  Write('  Recepteur : ',ListenerKindDesc(P^.Kind),' "',PS(P^.A),'"');
  If PS(P^.B)<>''Then Write(' -> ',PS(P^.B));
  If P^.Off Then Write(' (desactive)');
  WriteLn;
  P:=P^.Next;
 End;
End;

{ ====================================================================
  Enregistrement du plan au format PMT
  ==================================================================== }

Procedure WriteItemsPMT(Var F:Text;P:PItem);
Begin
 While P<>NIL do Begin
  If P^.Off Then Write(F,'-');
  Case P^.Kind of
   ikHeader:WriteLn(F,'HEADER=',PS(P^.A));
   ikParam:WriteLn(F,'PARAM=',PS(P^.A),'=',PS(P^.B));
   akBodyContains:WriteLn(F,'ASSERT_CONTAINS=',PS(P^.A));
   akBodyNotContains:WriteLn(F,'ASSERT_NOTCONTAINS=',PS(P^.A));
   akBodyEquals:WriteLn(F,'ASSERT_EQUALS=',PS(P^.A));
   akBodyNotEquals:WriteLn(F,'ASSERT_NOTEQUALS=',PS(P^.A));
   akHeaderContains:WriteLn(F,'ASSERT_HEADER=',PS(P^.A));
   akHeaderNotContains:WriteLn(F,'ASSERT_NOTHEADER=',PS(P^.A));
   akCodeIs:WriteLn(F,'ASSERT_CODE=',PS(P^.A));
   akCodeIsNot:WriteLn(F,'ASSERT_NOTCODE=',PS(P^.A));
   akMaxDuration:WriteLn(F,'ASSERT_DURATION=',P^.N);
   akMinSize:WriteLn(F,'ASSERT_MINSIZE=',P^.N);
   akMaxSize:WriteLn(F,'ASSERT_MAXSIZE=',P^.N);
   xkBoundary:WriteLn(F,'EXTRACT=',PS(P^.A),'|',PS(P^.B),'|',PS(P^.C),'|',P^.N,'|',PS(P^.D));
   xkJson:WriteLn(F,'EXTRACT_JSON=',PS(P^.A),'|',PS(P^.B),'|',PS(P^.D));
   xkHeader:WriteLn(F,'EXTRACT_HEADER=',PS(P^.A),'|',PS(P^.B),'|',PS(P^.D));
  End;
  P:=P^.Next;
 End;
End;

Function TimerKindName(K:Byte):String;
Begin
 Case K and $7F of
  tkConstant:TimerKindName:='CONSTANT';
  tkUniform:TimerKindName:='UNIFORM';
  tkGaussian:TimerKindName:='GAUSSIAN';
  Else TimerKindName:='NONE';
 End;
End;

Function SavePlanPMT(Const FileName:String):Boolean;
Var
 F:Text;
 G,I:Integer;
 S:PStep;
 C:PCsv;
 P:PItem;

 Procedure WriteCsv(Grp:Integer);
 Begin
  C:=CsvList;
  While C<>NIL do Begin
   If C^.Group=Grp Then Begin
    WriteLn(F);
    If C^.Disabled Then WriteLn(F,'[-CSV]')
                   Else WriteLn(F,'[CSV]');
    WriteLn(F,'FILE=',C^.FileName);
    WriteLn(F,'VARS=',C^.Names);
    If C^.Delim=#9 Then WriteLn(F,'DELIMITER=\t')
                   Else WriteLn(F,'DELIMITER=',C^.Delim);
    WriteLn(F,'RECYCLE=',BoolStr(C^.Recycle));
    WriteLn(F,'STOPTHREAD=',BoolStr(C^.StopThread));
   End;
   C:=C^.Next;
  End;
 End;

Begin
 SavePlanPMT:=False;
 Assign(F,FileName);
 {$I-}Rewrite(F);{$I+}
 If IOResult<>0 Then Begin
  WriteLn('Impossible de creer ',FileName);
  Exit;
 End;
 WriteLn(F,'; Plan de test PMETER ',PMeterVersion,' - genere le ',DateTimeStr);
 WriteLn(F);
 WriteLn(F,'[PLAN]');
 WriteLn(F,'NAME=',PlanName);
 If PlanComment<>''Then WriteLn(F,'COMMENT=',PlanComment);
 If BaseUrl<>''Then WriteLn(F,'BASEURL=',BaseUrl);
 If ProxyHost<>''Then WriteLn(F,'PROXY=',ProxyHost,':',ProxyPort);
 WriteLn(F,'COOKIES=',BoolStr(UseCookies));
 WriteLn(F,'KEEPALIVE=',BoolStr(UseKeepAlive));
 WriteLn(F,'TIMEOUT=',DefTimeout);
 WriteLn(F,'CONNECTTIMEOUT=',DefConnTimeout);
 WriteLn(F,'SERIAL=',BoolStr(SerialGroups));
 WriteLn(F,'APDEX_T=',ApdexT);
 WriteLn(F,'APDEX_F=',ApdexF);
 For I:=1 to VarCount do If VarUser[I]Then WriteLn(F,'VAR=',VarNames[I],'=',PS(VarDefs[I]));
 WriteItemsPMT(F,GlobalHeaders);
 WriteCsv(0);
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  MatchBlocks(G,False);
  WriteLn(F);
  If Disabled Then WriteLn(F,'[-THREADGROUP]')
              Else WriteLn(F,'[THREADGROUP]');
  WriteLn(F,'NAME=',Name);
  WriteLn(F,'THREADS=',Threads);
  WriteLn(F,'RAMPUP=',RampUp);
  If Loops<0 Then WriteLn(F,'LOOPS=INFINITE')
             Else WriteLn(F,'LOOPS=',Loops);
  If Duration>0 Then WriteLn(F,'DURATION=',Duration);
  If Delay>0 Then WriteLn(F,'DELAY=',Delay);
  Case OnError of
   oeStopThread:WriteLn(F,'ONERROR=STOPTHREAD');
   oeStopTest:WriteLn(F,'ONERROR=STOPTEST');
   oeNextLoop:WriteLn(F,'ONERROR=NEXTLOOP');
  End;
  If TimerKind<>tkNone Then Begin
   If(TimerKind and tkOff)<>0 Then Write(F,'-');
   WriteLn(F,'TIMER=',TimerKindName(TimerKind));
   WriteLn(F,'TIMERDELAY=',TimerDelay);
   WriteLn(F,'TIMERRANGE=',TimerRange);
  End;
  If Throughput>0 Then WriteLn(F,'THROUGHPUT=',RStr(Throughput,2)) Else
  If Throughput<0 Then WriteLn(F,'-THROUGHPUT=',RStr(-Throughput,2));
  WriteItemsPMT(F,Headers);
  WriteItemsPMT(F,Asserts);
  WriteCsv(G);
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   WriteLn(F);
   Write(F,'[');
   If S^.Disabled Then Write(F,'-');
   If IsBlockEnd(S^.Kind)Then Begin
    If S^.TxMatch>0 Then WriteLn(F,EndSectionName(Steps[S^.TxMatch]^.Kind),']')
                    Else WriteLn(F,'END]');
    Continue;
   End;
   WriteLn(F,StepKindName(S^.Kind),']');
   WriteLn(F,'NAME=',S^.Name);
   Case S^.Kind of
    skHttp:Begin
     WriteLn(F,'METHOD=',S^.Method);
     WriteLn(F,'URL=',PS(S^.Url));
     If PS(S^.Body)<>''Then WriteLn(F,'BODY=',PS(S^.Body));
     If PS(S^.BodyFile)<>''Then WriteLn(F,'BODYFILE=',PS(S^.BodyFile));
     If Not S^.Follow Then WriteLn(F,'FOLLOW=false');
     If Not S^.KeepAlive Then WriteLn(F,'KEEPALIVE=false');
     If S^.ConnTimeout>0 Then WriteLn(F,'CONNECTTIMEOUT=',S^.ConnTimeout);
    End;
    skTcp:Begin
     WriteLn(F,'HOST=',PS(S^.Url));
     If PS(S^.Params)<>''Then WriteLn(F,'SEND=',PS(S^.Params));
     If PS(S^.Expect)<>''Then WriteLn(F,'EXPECT=',PS(S^.Expect));
     If Not S^.ReadResp Then WriteLn(F,'READ=false');
    End;
    skFile:Begin
     WriteLn(F,'PATH=',PS(S^.Url));
     If PS(S^.Expect)<>''Then WriteLn(F,'MODE=',PS(S^.Expect));
     If S^.Size>0 Then WriteLn(F,'SIZE=',S^.Size);
    End;
    skExec:Begin
     WriteLn(F,'PROGRAM=',PS(S^.Url));
     If PS(S^.Params)<>''Then WriteLn(F,'PARAMS=',PS(S^.Params));
     If S^.ExitCode<0 Then WriteLn(F,'EXITCODE=ANY')
                      Else WriteLn(F,'EXITCODE=',S^.ExitCode);
    End;
    skDns:WriteLn(F,'HOST=',PS(S^.Url));
    skPause:WriteLn(F,'DURATION=',S^.Size);
    skLoop:If S^.Size<0 Then WriteLn(F,'COUNT=INFINITE')
                        Else WriteLn(F,'COUNT=',S^.Size);
   End;
   If S^.Timeout>0 Then WriteLn(F,'TIMEOUT=',S^.Timeout);
   If S^.Once and(S^.Kind<>skOnce)Then WriteLn(F,'ONCE=true');
   If PS(S^.Cond)<>''Then Begin
    If S^.Kind in[skIf,skWhile]Then WriteLn(F,'CONDITION=',PS(S^.Cond))
                               Else WriteLn(F,'IF=',PS(S^.Cond));
   End;
   If S^.TimerKind<>tkNone Then Begin
    If(S^.TimerKind and tkOff)<>0 Then Write(F,'-');
    WriteLn(F,'TIMER=',TimerKindName(S^.TimerKind));
    WriteLn(F,'TIMERDELAY=',S^.TimerDelay);
    WriteLn(F,'TIMERRANGE=',S^.TimerRange);
   End;
   If S^.Think>0 Then WriteLn(F,'THINK=',S^.Think);
   WriteItemsPMT(F,S^.Headers);
   WriteItemsPMT(F,S^.ParamList);
   WriteItemsPMT(F,S^.Asserts);
   WriteItemsPMT(F,S^.Extracts);
  End;
 End;
 P:=Listeners;
 While P<>NIL do Begin
  WriteLn(F);
  If P^.Off Then WriteLn(F,'[-LISTENER]')
            Else WriteLn(F,'[LISTENER]');
  WriteLn(F,'NAME=',PS(P^.A));
  WriteLn(F,'TYPE=',ListenerTypeName(P^.Kind));
  If PS(P^.B)<>''Then WriteLn(F,'FILE=',PS(P^.B));
  P:=P^.Next;
 End;
 Close(F);
 SavePlanPMT:=True;
End;

 { Ecrit un plan d'exemple documente }
Function WriteSamplePlan(Const FileName:String):Boolean;
Var
 F:Text;
Begin
 WriteSamplePlan:=False;
 Assign(F,FileName);
 {$I-}Rewrite(F);{$I+}
 If IOResult<>0 Then Exit;
 WriteLn(F,'; ================================================================');
 WriteLn(F,'; Plan de test d''exemple pour PMETER ',PMeterVersion);
 WriteLn(F,'; Execution : PMETER /PLAN:',FileName,' /JTL:resultats.jtl /HTML:rapport.html');
 WriteLn(F,'; ================================================================');
 WriteLn(F);
 WriteLn(F,'[PLAN]');
 WriteLn(F,'NAME=Exemple de test de charge');
 WriteLn(F,'COMMENT=Site de demonstration');
 WriteLn(F,'; Variables globales, utilisables avec ${nom}');
 WriteLn(F,'VAR=host=localhost');
 WriteLn(F,'VAR=port=8080');
 WriteLn(F,'; URL par defaut pour les chemins relatifs (HTTP Request Defaults)');
 WriteLn(F,'BASEURL=http://${host}:${port}');
 WriteLn(F,'HEADER=Accept-Language: fr-CA');
 WriteLn(F,'COOKIES=true');
 WriteLn(F,'KEEPALIVE=true');
 WriteLn(F,'TIMEOUT=30000');
 WriteLn(F,'; Seuils APDEX en millisecondes (satisfaisant / tolerable)');
 WriteLn(F,'APDEX_T=500');
 WriteLn(F,'APDEX_F=1500');
 WriteLn(F,'; PROXY=mandataire:3128');
 WriteLn(F);
 WriteLn(F,'[THREADGROUP]');
 WriteLn(F,'NAME=Visiteurs');
 WriteLn(F,'THREADS=10');
 WriteLn(F,'; Montee en charge en secondes');
 WriteLn(F,'RAMPUP=5');
 WriteLn(F,'; Nombre d''iterations (INFINITE avec DURATION)');
 WriteLn(F,'LOOPS=20');
 WriteLn(F,'; DURATION=60');
 WriteLn(F,'; CONTINUE, NEXTLOOP, STOPTHREAD ou STOPTEST');
 WriteLn(F,'ONERROR=CONTINUE');
 WriteLn(F,'; Minuterie appliquee avant chaque echantillon');
 WriteLn(F,'TIMER=UNIFORM');
 WriteLn(F,'TIMERDELAY=200');
 WriteLn(F,'TIMERRANGE=300');
 WriteLn(F,'; THROUGHPUT=600  (echantillons par minute pour le groupe)');
 WriteLn(F);
 WriteLn(F,'; Donnees de test lues a chaque iteration');
 WriteLn(F,'; [CSV]');
 WriteLn(F,'; FILE=utilisateurs.csv');
 WriteLn(F,'; VARS=user,password');
 WriteLn(F,'; RECYCLE=true');
 WriteLn(F);
 WriteLn(F,'[HTTP]');
 WriteLn(F,'NAME=Page d''accueil');
 WriteLn(F,'METHOD=GET');
 WriteLn(F,'URL=/');
 WriteLn(F,'ASSERT_CODE=200');
 WriteLn(F,'ASSERT_DURATION=2000');
 WriteLn(F);
 WriteLn(F,'[TRANSACTION]');
 WriteLn(F,'NAME=Recherche complete');
 WriteLn(F);
 WriteLn(F,'[HTTP]');
 WriteLn(F,'NAME=Recherche');
 WriteLn(F,'URL=/search');
 WriteLn(F,'PARAM=q=article ${__Random(1,500)}');
 WriteLn(F,'PARAM=page=1');
 WriteLn(F,'ASSERT_CODE=200');
 WriteLn(F,'; Extraction entre deux bornes : variable|gauche|droite|occurrence|defaut');
 WriteLn(F,'EXTRACT=lien|href="|"|1|/');
 WriteLn(F);
 WriteLn(F,'[HTTP]');
 WriteLn(F,'NAME=Detail');
 WriteLn(F,'URL=${lien}');
 WriteLn(F,'ASSERT_NOTCONTAINS=Exception');
 WriteLn(F);
 WriteLn(F,'[ENDTRANSACTION]');
 WriteLn(F);
 WriteLn(F,'[HTTP]');
 WriteLn(F,'NAME=API connexion');
 WriteLn(F,'METHOD=POST');
 WriteLn(F,'URL=/api/login');
 WriteLn(F,'HEADER=Content-Type: application/json');
 WriteLn(F,'BODY={"user":"demo${__threadNum}","password":"secret"}');
 WriteLn(F,'ONCE=true');
 WriteLn(F,'EXTRACT_JSON=jeton|$.token|AUCUN');
 WriteLn(F);
 WriteLn(F,'[HTTP]');
 WriteLn(F,'NAME=API profil');
 WriteLn(F,'URL=/api/profile');
 WriteLn(F,'HEADER=Authorization: Bearer ${jeton}');
 WriteLn(F,'IF=${jeton}!=AUCUN');
 WriteLn(F,'THINK=500');
 WriteLn(F);
 WriteLn(F,'; Autres echantillonneurs :');
 WriteLn(F,'; [TCP]   HOST=serveur:port  SEND=texte\r\n  EXPECT=OK');
 WriteLn(F,'; [DNS]   HOST=www.exemple.com');
 WriteLn(F,'; [FILE]  PATH=donnees.dat  MODE=READ|OPEN|WRITE  SIZE=65536');
 WriteLn(F,'; [EXEC]  PROGRAM=programme  PARAMS=arguments  EXITCODE=0|ANY');
 WriteLn(F,'; [PAUSE] DURATION=1000');
 Close(F);
 WriteSamplePlan:=True;
End;

{ ====================================================================
  Importation d'un plan Apache JMeter (.JMX)
  Lecteur XML minimal (balises, attributs, texte, entites, CDATA).
  ==================================================================== }

Const
 okNone=0;
 okPlan=1;
 okGroup=2;
 okSampler=3;
 okTx=4;
 okOnce=5;
 okOther=6;
 okConfig=7;
 MaxJFrames=64;
 MaxJArgs=32;

Type
 TJFrame=Record
  Tag:String[40];
  IsHash:Boolean;
  Owner:Byte;
  Skip:Boolean;
 End;

Var
 XF:File;
 XBuf:Array[0..2047] of Char;
 XPos,XLen:Integer;
 XEof:Boolean;
 XAttrN:Array[1..10] of String[40];
 XAttrV:Array[1..10] of String;
 XAttrCount:Integer;
 JFrames:Array[1..MaxJFrames] of TJFrame;
 JDepth:Integer;
 JPendOwner:Byte;
 JPendSkip:Boolean;
  { Element de test courant }
 JElem:String[40];
 JElemOwner:Byte;
 JElemSkip:Boolean;
 JElemOff:Boolean;      { Element desactive (enabled="false") }
 JLst:PItem;            { Recepteur en cours }
 JStep:PStep;
 JTargetStep:PStep;
 JTargetLevel:Byte;     { okSampler, okGroup, okPlan }
 JPropName:String[80];
 JElemType:String[40];
 JColl:String[60];
 JDoubleName:String[80];
  { Valeurs temporaires }
 JDomain,JPort,JProto,JPath:String;
 JBodyRaw,JSched:Boolean;
 JDuration:LongInt;
 JArgName,JArgValue:String;
 JArgN,JArgV:Array[1..MaxJArgs] of PStr;
 JArgCount:Integer;
 JAStr:Array[1..8] of String;
 JAStrCount:Integer;
 JAField:String[60];
 JAType:LongInt;
 JRefName,JLeft,JRight,JDefault:String;
 JMatch:LongInt;
 JTimerDelay,JTimerRange:LongInt;
 JThroughput:Real;
 JSizeOp:LongInt;
 JSize:LongInt;
 JCsv:PCsv;
 JWarnList:String;
 JUseHeaders:Boolean;

Function XGetChar(Var C:Char):Boolean;
Var
 Got:{$IFDEF FPC}LongInt{$ELSE}Word{$ENDIF};
Begin
 XGetChar:=False;
 If XPos>=XLen Then Begin
  If XEof Then Exit;
  BlockRead(XF,XBuf,SizeOf(XBuf),Got);
  XLen:=Got;
  XPos:=0;
  If Got=0 Then Begin
   XEof:=True;
   Exit;
  End;
 End;
 C:=XBuf[XPos];
 Inc(XPos);
 XGetChar:=True;
End;

Function XmlDecode(Const S:String):String;
Var
 R,E:String;
 I,P:Integer;
 N:LongInt;
Begin
 If Pos('&',S)=0 Then Begin
  XmlDecode:=S;
  Exit;
 End;
 R:='';
 I:=1;
 While I<=Length(S)do Begin
  If S[I]='&'Then Begin
   P:=I+1;
   While(P<=Length(S))and(S[P]<>';')and(P-I<10)do Inc(P);
   If(P<=Length(S))and(S[P]=';')Then Begin
    E:=Copy(S,I+1,P-I-1);
    If E='lt'Then R:=R+'<' Else
    If E='gt'Then R:=R+'>' Else
    If E='amp'Then R:=R+'&' Else
    If E='quot'Then R:=R+'"' Else
    If E='apos'Then R:=R+'''' Else
    If(E<>'')and(E[1]='#')Then Begin
     If(Length(E)>1)and(E[2]in['x','X'])Then Begin
      N:=0;
      For P:=3 to Length(E)do If HexVal(E[P])>=0 Then N:=N*16+HexVal(E[P]);
     End
      Else
     N:=StrToLong(Copy(E,2,10),32);
     If N=10 Then R:=R+#10 Else
     If N=13 Then R:=R+#13 Else
     If N=9 Then R:=R+#9 Else
     If(N>=32)and(N<256)Then R:=R+Chr(N)
                        Else R:=R+'?';
    End
     Else
    R:=R+'&'+E+';';
    I:=P+1;
    Continue;
   End;
  End;
  R:=R+S[I];
  Inc(I);
 End;
 XmlDecode:=R;
End;

Function XAttr(Const N:String):String;
Var
 I:Integer;
Begin
 XAttr:='';
 For I:=1 to XAttrCount do If XAttrN[I]=N Then Begin
  XAttr:=XmlDecode(XAttrV[I]);
  Exit;
 End;
End;

Procedure JWarn(Const S:String);
Begin
 If Pos(' '+S+',',JWarnList)=0 Then Begin
  If Length(JWarnList)+Length(S)<250 Then JWarnList:=JWarnList+' '+S+',';
 End;
End;

Function JInSkip:Boolean;
Var
 I:Integer;
Begin
 JInSkip:=False;
 For I:=1 to JDepth do If JFrames[I].Skip Then Begin
  JInSkip:=True;
  Exit;
 End;
End;

 { Proprietaire du hashTree englobant le plus proche }
Function JContext:Byte;
Var
 I:Integer;
Begin
 JContext:=okNone;
 For I:=JDepth downto 1 do If JFrames[I].IsHash and(JFrames[I].Owner<>okOther)and
                              (JFrames[I].Owner<>okNone)Then Begin
  JContext:=JFrames[I].Owner;
  Exit;
 End;
End;

Function JInOnce:Boolean;
Var
 I:Integer;
Begin
 JInOnce:=False;
 For I:=1 to JDepth do If JFrames[I].IsHash and(JFrames[I].Owner=okOnce)Then JInOnce:=True;
End;

Procedure JResetTemp;
Var
 I:Integer;
Begin
 JDomain:='';
 JPort:='';
 JProto:='';
 JPath:='';
 JBodyRaw:=False;
 JSched:=False;
 JDuration:=0;
 For I:=1 to JArgCount do FreePStr(JArgN[I]);
 For I:=1 to JArgCount do FreePStr(JArgV[I]);
 JArgCount:=0;
 JAStrCount:=0;
 JAField:='';
 JAType:=0;
 JRefName:='';
 JLeft:='';
 JRight:='';
 JDefault:='';
 JMatch:=1;
 JTimerDelay:=0;
 JTimerRange:=0;
 JThroughput:=0;
 JSizeOp:=0;
 JSize:=0;
 JCsv:=NIL;
 JUseHeaders:=False;
End;

Procedure JAddAssert(Kind:Byte;Const A:String;N:LongInt);
Begin
 LastItem:=NIL;
 If JTargetLevel=okSampler Then AddItem(JTargetStep^.Asserts,Kind,A,'','','',N) Else
 If(JTargetLevel=okGroup)and(GroupCount>0)Then AddItem(Groups[GroupCount]^.Asserts,Kind,A,'','','',N)
  Else JWarn('assertion globale');
 If JElemOff and(LastItem<>NIL)Then LastItem^.Off:=True;
End;

Procedure JAddExtract(Kind:Byte;Const A,B,C,D:String;N:LongInt);
Begin
 LastItem:=NIL;
 If JTargetLevel=okSampler Then AddItem(JTargetStep^.Extracts,Kind,A,B,C,D,N)
                           Else JWarn('extracteur hors echantillonneur');
 If JElemOff and(LastItem<>NIL)Then LastItem^.Off:=True;
End;

Procedure JStartElement(Const Tag:String);
Var
 Ctx:Byte;
 TestName:String;
 G:Integer;
Begin
 JElem:=Tag;
 JElemOff:=XAttr('enabled')='false';
 JElemSkip:=False;
 JLst:=NIL;
 JElemOwner:=okOther;
 JStep:=NIL;
 JResetTemp;
 If JElemSkip Then Exit;
 TestName:=XAttr('testname');
 Ctx:=JContext;
 JTargetStep:=NIL;
 JTargetLevel:=okPlan;
 If Ctx=okSampler Then Begin
  If StepCount>0 Then JTargetStep:=Steps[StepCount];
  JTargetLevel:=okSampler;
 End
  Else
 If Ctx in[okGroup,okTx,okOnce]Then JTargetLevel:=okGroup;
 If Tag='TestPlan'Then Begin
  JElemOwner:=okPlan;
  If TestName<>''Then PlanName:=TestName;
 End
  Else
 If(Tag='ThreadGroup')or(Tag='SetupThreadGroup')or(Tag='PostThreadGroup')Then Begin
  JElemOwner:=okGroup;
  G:=NewGroup(TestName);
  If G>0 Then Begin
   Groups[G]^.Loops:=1;
   Groups[G]^.Disabled:=JElemOff;
  End;
 End
  Else
 If(Tag='HTTPSamplerProxy')or(Tag='HTTPSampler')or(Tag='HTTPSampler2')Then Begin
  JElemOwner:=okSampler;
  JStep:=NewStep(skHttp);
 End
  Else
 If Tag='TCPSampler'Then Begin
  JElemOwner:=okSampler;
  JStep:=NewStep(skTcp);
 End
  Else
 If Tag='SystemSampler'Then Begin
  JElemOwner:=okSampler;
  JStep:=NewStep(skExec);
 End
  Else
 If(Tag='TestAction')or(Tag='DebugSampler')Then Begin
  JElemOwner:=okSampler;
  JStep:=NewStep(skPause);
 End
  Else
 If Tag='TransactionController'Then Begin
  JElemOwner:=okTx;
  JStep:=NewStep(skTxBegin);
 End
  Else
 If(Tag='OnceOnlyController')or(Tag='IfController')or(Tag='LoopController')or
   (Tag='WhileController')or(Tag='GenericController')Then Begin
  JElemOwner:=okTx;
  If Tag='OnceOnlyController'Then JStep:=NewStep(skOnce) Else
  If Tag='IfController'Then JStep:=NewStep(skIf) Else
  If Tag='LoopController'Then JStep:=NewStep(skLoop) Else
  If Tag='WhileController'Then JStep:=NewStep(skWhile)
                          Else JStep:=NewStep(skSimple);
 End
  Else
 If(Tag='HeaderManager')or(Tag='CookieManager')or(Tag='ConfigTestElement')or
   (Tag='Arguments')or(Tag='CSVDataSet')or(Tag='ConstantTimer')or
   (Tag='UniformRandomTimer')or(Tag='GaussianRandomTimer')or
   (Tag='ConstantThroughputTimer')or(Tag='ResponseAssertion')or
   (Tag='DurationAssertion')or(Tag='SizeAssertion')or(Tag='BoundaryExtractor')or
   (Tag='RegexExtractor')or(Tag='JSONPostProcessor')Then Begin
  JElemOwner:=okConfig;
  If(Tag='CookieManager')and Not JElemOff Then UseCookies:=True;
  If Tag='CSVDataSet'Then Begin
   JCsv:=NewCsv;
   JCsv^.Disabled:=JElemOff;
   If JTargetLevel=okPlan Then JCsv^.Group:=0;
  End;
 End
  Else
 If Tag='ResultCollector'Then Begin
  JElemOwner:=okConfig;
  TestName:=XAttr('guiclass');
  If TestName='StatVisualizer'Then G:=lkAggregate Else
  If TestName='ViewResultsFullVisualizer'Then G:=lkTree Else
  If(TestName='GraphVisualizer')or(TestName='RespTimeGraphVisualizer')Then G:=lkGraph Else
  If TestName='SimpleDataWriter'Then G:=lkWriter
                                Else G:=lkSummary;
  JLst:=AddItem(Listeners,G,XAttr('testname'),'','','',0);
  JLst^.Off:=JElemOff;
  TestName:='';
 End
  Else
 If(Tag='Summariser')or(Tag='BackendListener')or
   (Tag='CacheManager')or(Tag='AuthManager')or(Tag='DNSCacheManager')Then JElemOwner:=okOther
  Else
 Begin
  JWarn(Tag);
  JElemOwner:=okOther;
 End;
 If(JStep<>NIL)Then Begin
  If TestName<>''Then JStep^.Name:=Copy(TestName,1,80);
  JStep^.Disabled:=JElemOff;
 End;
End;

Procedure JProp(Const PN,Value:String);
Var
 V:String;
Begin
 If JElemSkip Then Exit;
 V:=Value;
  { Arguments des echantillonneurs, en-tetes, variables }
 If(PN='Argument.name')or(PN='Header.name')Then Begin
  JArgName:=V;
  Exit;
 End;
 If(PN='Argument.value')or(PN='Header.value')Then Begin
  JArgValue:=V;
  Exit;
 End;
 If(JColl='Asserion.test_strings')or(JColl='Assertion.test_strings')Then Begin
  If JAStrCount<8 Then Begin
   Inc(JAStrCount);
   JAStr[JAStrCount]:=V;
  End;
  Exit;
 End;
 If JElem='TestPlan'Then Begin
  If PN='TestPlan.serialize_threadgroups'Then SerialGroups:=StrToBool(V,False) Else
  If PN='TestPlan.comments'Then PlanComment:=V;
 End
  Else
 If JElem='ResultCollector'Then Begin
  If JLst<>NIL Then Begin
   If PN='filename'Then SetPStr(JLst^.B,V) Else
   If(PN='TestPlan.comments')and(V='PMETER|HTML')Then JLst^.Kind:=lkHtml;
  End;
 End
  Else
 If(JStep<>NIL)and(JStep^.Kind in[skIf,skWhile,skLoop,skOnce,skSimple,skTxBegin])Then Begin
  If(PN='IfController.condition')or(PN='WhileController.condition')Then SetPStr(JStep^.Cond,V) Else
  If PN='LoopController.loops'Then JStep^.Size:=StrToLong(V,1) Else
  If PN='LoopController.continue_forever'Then Begin
   If StrToBool(V,False)and(JStep^.Size<=0)Then JStep^.Size:=-1;
  End;
 End
  Else
 If(JElemOwner=okGroup)and(GroupCount>0)Then With Groups[GroupCount]^ do Begin
  If PN='ThreadGroup.num_threads'Then Threads:=StrToLong(V,1) Else
  If PN='ThreadGroup.ramp_time'Then RampUp:=StrToLong(V,0) Else
  If PN='LoopController.loops'Then Begin
   Loops:=StrToLong(V,1);
   If Loops<0 Then Loops:=-1;
  End
   Else
  If PN='LoopController.continue_forever'Then Begin
   If StrToBool(V,False)and(Loops=0)Then Loops:=-1;
  End
   Else
  If PN='ThreadGroup.scheduler'Then JSched:=StrToBool(V,False) Else
  If PN='ThreadGroup.duration'Then JDuration:=StrToLong(V,0) Else
  If PN='ThreadGroup.delay'Then Delay:=StrToLong(V,0) Else
  If PN='ThreadGroup.on_sample_error'Then Begin
   If V='stopthread'Then OnError:=oeStopThread Else
   If(V='stoptest')or(V='stoptestnow')Then OnError:=oeStopTest Else
   If V='startnextloop'Then OnError:=oeNextLoop
                       Else OnError:=oeContinue;
  End;
 End
  Else
 If(JStep<>NIL)and(JStep^.Kind=skHttp)Then Begin
  If PN='HTTPSampler.domain'Then JDomain:=V Else
  If PN='HTTPSampler.port'Then JPort:=V Else
  If PN='HTTPSampler.protocol'Then JProto:=V Else
  If PN='HTTPSampler.path'Then JPath:=V Else
  If PN='HTTPSampler.method'Then JStep^.Method:=UpStr(Copy(V,1,12)) Else
  If PN='HTTPSampler.follow_redirects'Then JStep^.Follow:=StrToBool(V,True) Else
  If PN='HTTPSampler.auto_redirects'Then Begin
   If StrToBool(V,False)Then JStep^.Follow:=True;
  End
   Else
  If PN='HTTPSampler.use_keepalive'Then JStep^.KeepAlive:=StrToBool(V,True) Else
  If PN='HTTPSampler.connect_timeout'Then JStep^.ConnTimeout:=StrToLong(V,0) Else
  If PN='HTTPSampler.response_timeout'Then JStep^.Timeout:=StrToLong(V,0) Else
  If PN='HTTPSampler.postBodyRaw'Then JBodyRaw:=StrToBool(V,False);
 End
  Else
 If(JStep<>NIL)and(JStep^.Kind=skTcp)Then Begin
  If PN='TCPSampler.server'Then JDomain:=V Else
  If PN='TCPSampler.port'Then JPort:=V Else
  If PN='TCPSampler.request'Then SetPStr(JStep^.Params,V) Else
  If(PN='TestPlan.comments')and(FieldOf(V,'|',1)='PMETER')and(FieldOf(V,'|',2)='EXPECT')Then
   SetPStr(JStep^.Expect,Copy(V,15,255)) Else
  If PN='TCPSampler.timeout'Then JStep^.Timeout:=StrToLong(V,0);
 End
  Else
 If(JStep<>NIL)and(JStep^.Kind=skExec)Then Begin
  If PN='SystemSampler.command'Then SetPStr(JStep^.Url,V) Else
  If PN='SystemSampler.expectedReturnCode'Then JStep^.ExitCode:=StrToLong(V,0) Else
  If PN='SystemSampler.checkReturnCode'Then Begin
   If Not StrToBool(V,False)Then JStep^.ExitCode:=-1;
  End;
 End
  Else
 If(JStep<>NIL)and(JStep^.Kind=skPause)Then Begin
  If PN='ActionProcessor.duration'Then JStep^.Size:=StrToLong(V,0) Else
  If(PN='TestPlan.comments')and(FieldOf(V,'|',1)='PMETER')Then Begin
   If FieldOf(V,'|',2)='DNS'Then Begin
    JStep^.Kind:=skDns;
    SetPStr(JStep^.Url,Copy(V,12,255));
   End
    Else
   If FieldOf(V,'|',2)='FILE'Then Begin
    JStep^.Kind:=skFile;
    SetPStr(JStep^.Expect,FieldOf(V,'|',3));
    JStep^.Size:=StrToLong(FieldOf(V,'|',4),0);
    SetPStr(JStep^.Url,FieldOf(V,'|',5));
   End;
  End;
 End
  Else
 If JElem='ConfigTestElement'Then Begin
  If PN='HTTPSampler.domain'Then JDomain:=V Else
  If PN='HTTPSampler.port'Then JPort:=V Else
  If PN='HTTPSampler.protocol'Then JProto:=V Else
  If PN='HTTPSampler.connect_timeout'Then DefConnTimeout:=StrToLong(V,DefConnTimeout) Else
  If PN='HTTPSampler.response_timeout'Then DefTimeout:=StrToLong(V,DefTimeout);
 End
  Else
 If(JElem='CSVDataSet')and(JCsv<>NIL)Then Begin
  If PN='filename'Then JCsv^.FileName:=V Else
  If PN='variableNames'Then JCsv^.Names:=V Else
  If PN='delimiter'Then Begin
   If V='\t'Then JCsv^.Delim:=#9 Else
   If V<>''Then JCsv^.Delim:=V[1];
  End
   Else
  If PN='recycle'Then JCsv^.Recycle:=StrToBool(V,True) Else
  If PN='stopThread'Then JCsv^.StopThread:=StrToBool(V,False);
 End
  Else
 If PN='ConstantTimer.delay'Then JTimerDelay:=StrToLong(V,0) Else
 If PN='RandomTimer.range'Then JTimerRange:=Trunc(StrToRealDef(V,0)) Else
 If PN='throughput'Then JThroughput:=StrToRealDef(V,0) Else
 If PN='Assertion.test_field'Then JAField:=V Else
 If PN='Assertion.test_type'Then JAType:=StrToLong(V,2) Else
 If PN='DurationAssertion.duration'Then JSize:=StrToLong(V,0) Else
 If PN='SizeAssertion.size'Then JSize:=StrToLong(V,0) Else
 If PN='SizeAssertion.operator'Then JSizeOp:=StrToLong(V,1) Else
 If(PN='BoundaryExtractor.refname')or(PN='RegexExtractor.refname')or
   (PN='JSONPostProcessor.referenceNames')Then JRefName:=FieldOf(V,';',1) Else
 If PN='BoundaryExtractor.lboundary'Then JLeft:=V Else
 If PN='BoundaryExtractor.rboundary'Then JRight:=V Else
 If PN='RegexExtractor.regex'Then RegexToBoundary(V,JLeft,JRight) Else
 If PN='JSONPostProcessor.jsonPathExprs'Then Begin
  JLeft:=FieldOf(V,';',1);
  While(JLeft<>'')and(JLeft[1]in['$','.'])do Delete(JLeft,1,1);
  While Pos('.',JLeft)>0 do Delete(JLeft,1,Pos('.',JLeft));
 End
  Else
 If(PN='BoundaryExtractor.match_number')or(PN='RegexExtractor.match_number')or
   (PN='JSONPostProcessor.match_numbers')Then JMatch:=StrToLong(FieldOf(V,';',1),1) Else
 If(PN='BoundaryExtractor.default')or(PN='RegexExtractor.default')or
   (PN='JSONPostProcessor.defaultValues')Then JDefault:=FieldOf(V,';',1) Else
 If(PN='RegexExtractor.useHeaders')or(PN='BoundaryExtractor.useHeaders')Then
  JUseHeaders:=(V='true');
End;

 { Fin d'un elementProp : arguments, en-tetes, variables }
Procedure JEndElementProp;
Begin
 If JElemSkip Then Exit;
 If(JElemType='Header')Then Begin
  If JTargetLevel=okSampler Then AddItem(JTargetStep^.Headers,ikHeader,JArgName+': '+JArgValue,'','','',0) Else
  If(JTargetLevel=okGroup)and(GroupCount>0)Then
   AddItem(Groups[GroupCount]^.Headers,ikHeader,JArgName+': '+JArgValue,'','','',0)
  Else AddItem(GlobalHeaders,ikHeader,JArgName+': '+JArgValue,'','','',0);
  If JElemOff Then LastItem^.Off:=True;
 End
  Else
 If(JElemType='HTTPArgument')or(JElemType='Argument')Then Begin
  If(JStep<>NIL)and(JStep^.Kind=skHttp)Then Begin
   If JArgCount<MaxJArgs Then Begin
    Inc(JArgCount);
    JArgN[JArgCount]:=NewPStr(JArgName);
    JArgV[JArgCount]:=NewPStr(JArgValue);
   End;
  End
   Else
  If(JStep<>NIL)and(JStep^.Kind=skExec)Then Begin
   If PS(JStep^.Params)=''Then SetPStr(JStep^.Params,JArgValue)
                         Else SetPStr(JStep^.Params,PS(JStep^.Params)+' '+JArgValue);
  End
   Else
  If(JElem='TestPlan')or(JElem='Arguments')Then Begin
   If JArgName<>''Then SetGlobalVar(JArgName,JArgValue);
  End;
 End;
 JArgName:='';
 JArgValue:='';
End;

Function JUrlOf(Const Proto,Domain,Port,Path:String):String;
Var
 U,P:String;
Begin
 P:=Proto;
 If P=''Then P:='http';
 If Domain=''Then U:=Path
  Else
 Begin
  U:=P+'://'+Domain;
  If(Port<>'')and Not((P='http')and(Port='80'))and Not((P='https')and(Port='443'))Then
   U:=U+':'+Port;
  If(Path<>'')and(Path[1]<>'/')Then U:=U+'/';
  U:=U+Path;
 End;
 If U=''Then U:='/';
 JUrlOf:=U;
End;

Procedure JEndTestElement;
Var
 I:Integer;
 K:Byte;
 Neg:Boolean;
Begin
 If JElemSkip Then Begin
  JPendOwner:=okOther;
  JPendSkip:=True;
  Exit;
 End;
 JPendOwner:=JElemOwner;
 JPendSkip:=False;
 If(JStep<>NIL)and(JStep^.Kind=skHttp)Then Begin
  SetPStr(JStep^.Url,JUrlOf(JProto,JDomain,JPort,JPath));
  If JBodyRaw and(JArgCount>0)Then SetPStr(JStep^.Body,PS(JArgV[1]))
   Else
  For I:=1 to JArgCount do AddItem(JStep^.ParamList,ikParam,PS(JArgN[I]),PS(JArgV[I]),'','',0);
 End
  Else
 If(JStep<>NIL)and(JStep^.Kind=skTcp)Then Begin
  If JPort<>''Then SetPStr(JStep^.Url,JDomain+':'+JPort)
              Else SetPStr(JStep^.Url,JDomain);
 End
  Else
 If(JElemOwner=okGroup)and(GroupCount>0)Then Begin
  If JSched Then Groups[GroupCount]^.Duration:=JDuration
            Else Groups[GroupCount]^.Duration:=0;
  If(Groups[GroupCount]^.Loops=-1)and(Groups[GroupCount]^.Duration=0)Then
   WriteLn('Avertissement : groupe "',Groups[GroupCount]^.Name,'" en boucle infinie.');
 End
  Else
 If(JElem='ConfigTestElement')and Not JElemOff Then Begin
  If JDomain<>''Then BaseUrl:=JUrlOf(JProto,JDomain,JPort,'');
  If(BaseUrl<>'')and(BaseUrl[Length(BaseUrl)]='/')Then Delete(BaseUrl,Length(BaseUrl),1);
 End
  Else
 If(JElem='ConstantTimer')or(JElem='UniformRandomTimer')or(JElem='GaussianRandomTimer')Then Begin
  If JElem='ConstantTimer'Then K:=tkConstant Else
  If JElem='UniformRandomTimer'Then K:=tkUniform
                               Else K:=tkGaussian;
  If JElemOff Then K:=K or tkOff;
  If JTargetLevel=okSampler Then Begin
   JTargetStep^.TimerKind:=K;
   JTargetStep^.TimerDelay:=JTimerDelay;
   JTargetStep^.TimerRange:=JTimerRange;
  End
   Else
  If GroupCount>0 Then Begin
   Groups[GroupCount]^.TimerKind:=K;
   Groups[GroupCount]^.TimerDelay:=JTimerDelay;
   Groups[GroupCount]^.TimerRange:=JTimerRange;
  End;
 End
  Else
 If JElem='ConstantThroughputTimer'Then Begin
  If GroupCount>0 Then Begin
   Groups[GroupCount]^.Throughput:=JThroughput;
   If JElemOff Then Groups[GroupCount]^.Throughput:=-Abs(JThroughput);
  End;
 End
  Else
 If JElem='ResponseAssertion'Then Begin
  Neg:=(JAType and 4)<>0;
  For I:=1 to JAStrCount do Begin
   If(JAField='Assertion.response_code')Then Begin
    If Neg Then JAddAssert(akCodeIsNot,JAStr[I],0)
           Else JAddAssert(akCodeIs,JAStr[I],0);
   End
    Else
   If(JAField='Assertion.response_headers')Then Begin
    If Neg Then JAddAssert(akHeaderNotContains,JAStr[I],0)
           Else JAddAssert(akHeaderContains,JAStr[I],0);
   End
    Else
   If(JAType and 8)<>0 Then Begin
    If Neg Then JAddAssert(akBodyNotEquals,JAStr[I],0)
           Else JAddAssert(akBodyEquals,JAStr[I],0);
   End
    Else
   Begin
    If Neg Then JAddAssert(akBodyNotContains,JAStr[I],0)
           Else JAddAssert(akBodyContains,JAStr[I],0);
   End;
  End;
 End
  Else
 If JElem='DurationAssertion'Then JAddAssert(akMaxDuration,'',JSize) Else
 If JElem='SizeAssertion'Then Begin
  If JSizeOp in[3,5]Then JAddAssert(akMinSize,'',JSize) Else
  If JSizeOp in[4,6]Then JAddAssert(akMaxSize,'',JSize) Else
  If JSizeOp=1 Then Begin
   JAddAssert(akMinSize,'',JSize);
   JAddAssert(akMaxSize,'',JSize);
  End;
 End
  Else
 If(JElem='BoundaryExtractor')or(JElem='RegexExtractor')Then Begin
  If JUseHeaders Then JAddExtract(xkBoundary,JRefName,JLeft,JRight,JDefault,JMatch)
                 Else JAddExtract(xkBoundary,JRefName,JLeft,JRight,JDefault,JMatch);
 End
  Else
 If JElem='JSONPostProcessor'Then JAddExtract(xkJson,JRefName,JLeft,'',JDefault,1);
 JResetTemp;
 JElem:='';
 JStep:=NIL;
End;

Procedure JOnStart(Const Tag:String);
Var
 F:TJFrame;
Begin
 F.Tag:=Copy(Tag,1,40);
 F.IsHash:=Tag='hashTree';
 F.Owner:=okNone;
 F.Skip:=False;
 If F.IsHash Then Begin
  F.Owner:=JPendOwner;
  F.Skip:=JPendSkip;
  JPendOwner:=okNone;
  JPendSkip:=False;
 End
  Else
 If Tag='elementProp'Then Begin
  JElemType:=XAttr('elementType');
  JArgName:='';
  JArgValue:='';
  If(JElemType='LoopController')and(JElem<>'')Then JElemType:='';
 End
  Else
 If Tag='collectionProp'Then JColl:=XAttr('name') Else
 If(Tag='stringProp')or(Tag='intProp')or(Tag='longProp')or(Tag='boolProp')Then
  JPropName:=XAttr('name')
  Else
 If(Tag='doubleProp')or(Tag='floatProp')Then JDoubleName:='' Else
 If(Tag='name')or(Tag='value')or(Tag='savedValue')Then Begin
 End
  Else
 If(XAttr('testclass')<>'')and(Tag<>'jmeterTestPlan')Then JStartElement(Tag);
 If JDepth<MaxJFrames Then Begin
  Inc(JDepth);
  JFrames[JDepth]:=F;
 End;
End;

Procedure JOnEnd(Const Tag,Text:String);
Var
 T:String;
Begin
 T:=XmlDecode(Text);
 If JDepth>0 Then Begin
  If JFrames[JDepth].IsHash and(JFrames[JDepth].Owner=okTx)and Not JFrames[JDepth].Skip and
     Not JInSkip Then NewStep(skTxEnd);
  Dec(JDepth);
 End;
 If(Tag='stringProp')or(Tag='intProp')or(Tag='longProp')or(Tag='boolProp')Then JProp(JPropName,T) Else
 If(Tag='name')Then JDoubleName:=T Else
 If(Tag='value')and(JDoubleName<>'')Then JProp(JDoubleName,T) Else
 If Tag='elementProp'Then Begin
  JEndElementProp;
  JElemType:='';
 End
  Else
 If Tag='collectionProp'Then JColl:='' Else
 If(Tag=JElem)and(JElem<>'')Then JEndTestElement;
End;

Function LoadPlanJMX(Const FileName:String):Boolean;
Var
 C:Char;
 Text,Name,AN,AV:String;
 Quote:Char;
 SelfClose:Boolean;
 Prev1,Prev2:Char;
Begin
 LoadPlanJMX:=False;
 Assign(XF,FileName);
 {$I-}Reset(XF,1);{$I+}
 If IOResult<>0 Then Begin
  WriteLn('Impossible d''ouvrir le plan JMeter ',FileName);
  Exit;
 End;
 XPos:=0;
 XLen:=0;
 XEof:=False;
 JDepth:=0;
 JPendOwner:=okNone;
 JPendSkip:=False;
 JElem:='';
 JElemType:='';
 JColl:='';
 JStep:=NIL;
 JArgCount:=0;
 JWarnList:='';
 UseCookies:=False;
 JResetTemp;
 Text:='';
 While XGetChar(C)do Begin
  If C<>'<'Then Begin
   If Length(Text)<255 Then Text:=Text+C;
   Continue;
  End;
  If Not XGetChar(C)Then Break;
  If C='?'Then Begin
   Prev1:=' ';
   While XGetChar(C)do Begin
    If(Prev1='?')and(C='>')Then Break;
    Prev1:=C;
   End;
  End
   Else
  If C='!'Then Begin
   Name:='';
   While(Length(Name)<7)and XGetChar(C)do Begin
    Name:=Name+C;
    If(Name='--')or(Name='[CDATA[')Then Break;
   End;
   Prev1:=' ';
   Prev2:=' ';
   If Name='[CDATA['Then Begin
    While XGetChar(C)do Begin
     If(Prev2=']')and(Prev1=']')and(C='>')Then Break;
     If(Prev2=']')and(Length(Text)<255)Then Text:=Text+Prev2;
     Prev2:=Prev1;
     Prev1:=C;
    End;
   End
    Else
   If Name='--'Then Begin
    While XGetChar(C)do Begin
     If(Prev2='-')and(Prev1='-')and(C='>')Then Break;
     Prev2:=Prev1;
     Prev1:=C;
    End;
   End
    Else
   While(C<>'>')and XGetChar(C)do;
  End
   Else
  If C='/'Then Begin
   Name:='';
   While XGetChar(C)and(C<>'>')do If C>' 'Then Name:=Name+C;
   JOnEnd(Name,Text);
   Text:='';
  End
   Else
  Begin
   Name:=C;
   SelfClose:=False;
   XAttrCount:=0;
   While XGetChar(C)and Not(C in[' ',#9,#13,#10,'/','>'])do Name:=Name+C;
    { Attributs }
   While Not(C='>')do Begin
    If C='/'Then SelfClose:=True Else
    If Not(C in[' ',#9,#13,#10])Then Begin
     AN:=C;
     While XGetChar(C)and Not(C in['=',' ','>','/'])do AN:=AN+C;
     While C=' 'do If Not XGetChar(C)Then Break;
     AV:='';
     If C='='Then Begin
      If Not XGetChar(C)Then Break;
      While C in[' ',#9]do If Not XGetChar(C)Then Break;
      If C in['"','''']Then Begin
       Quote:=C;
       While XGetChar(C)and(C<>Quote)do If Length(AV)<255 Then AV:=AV+C;
      End;
      If XAttrCount<10 Then Begin
       Inc(XAttrCount);
       XAttrN[XAttrCount]:=Copy(AN,1,40);
       XAttrV[XAttrCount]:=AV;
      End;
     End
      Else
     If C='>'Then Break
      Else
     If C='/'Then Begin
      SelfClose:=True;
     End;
    End;
    If C='>'Then Break;
    If Not XGetChar(C)Then Break;
   End;
   JOnStart(Name);
   Text:='';
   If SelfClose Then JOnEnd(Name,'');
  End;
 End;
 Close(XF);
 JResetTemp;
 If JWarnList<>''Then
  WriteLn('Avertissement : elements JMeter non pris en charge (ignores) :',JWarnList);
 PlanFile:=FileName;
 PlanLoaded:=True;
 LoadPlanJMX:=True;
End;

Function LoadPlan(Const FileName:String):Boolean;
Var
 Ext:String;
 P:Integer;
Begin
 ClearPlan;
 Ext:='';
 P:=Length(FileName);
 While(P>0)and(FileName[P]<>'.')and(FileName[P]<>'\')and(FileName[P]<>'/')do Dec(P);
 If(P>0)and(FileName[P]='.')Then Ext:=UpStr(Copy(FileName,P,10));
 If Ext='.JMX'Then LoadPlan:=LoadPlanJMX(FileName)
              Else LoadPlan:=LoadPlanPMT(FileName);
End;

{ ====================================================================
  Exportation du plan vers Apache JMeter (.JMX)
  ==================================================================== }

Procedure SplitUrlText(Const U:String;Var Proto,Host,Port,Path:String);
Var
 S:String;
 P:Integer;
Begin
 Proto:='';
 Host:='';
 Port:='';
 Path:=U;
 P:=Pos('://',U);
 If P=0 Then Exit;
 Proto:=LoStr(Copy(U,1,P-1));
 S:=Copy(U,P+3,255);
 P:=Pos('/',S);
 If P>0 Then Begin
  Path:=Copy(S,P,255);
  S:=Copy(S,1,P-1);
 End
  Else
 Path:='/';
 P:=Pos(':',S);
 If P>0 Then Begin
  Host:=Copy(S,1,P-1);
  Port:=Copy(S,P+1,255);
 End
  Else
 Host:=S;
End;

Function ExportJMX(Const FileName:String):Boolean;
Var
 F:Text;
 G,I,Lvl,Wrap:Integer;
 S:PStep;
 P:PItem;
 C:PCsv;
 Proto,Host,Port,Path,A,B:String;
 ExpOff:Boolean;

 Procedure Ln(Const T:String);
 Begin
  WriteLn(F,PadR('',Lvl*2),T);
 End;

  { Element de test : ajoute l'attribut enabled }
 Function Tc(Const T:String):String;
 Var
  K:Integer;
  E:String;
 Begin
  If(Copy(T,1,12)<>'<elementProp')and(Pos(' testname="',T)>0)and(Copy(T,Length(T),1)='>')Then Begin
   If ExpOff Then E:=' enabled="false"'
             Else E:=' enabled="true"';
   If Copy(T,Length(T)-1,2)='/>'Then K:=Length(T)-1
                                Else K:=Length(T);
   Tc:=Copy(T,1,K-1)+E+Copy(T,K,2);
  End
   Else
  Tc:=T;
 End;

 Procedure SProp(Const N,V:String);
 Begin
  Ln('<stringProp name="'+N+'">'+HtmlEsc(V)+'</stringProp>');
 End;

 Procedure BProp(Const N:String;V:Boolean);
 Begin
  Ln('<boolProp name="'+N+'">'+BoolStr(V)+'</boolProp>');
 End;

 Procedure Open(Const T:String);
 Begin
  Ln(Tc(T));
  Inc(Lvl);
 End;

 Procedure Close_(Const T:String);
 Begin
  Dec(Lvl);
  Ln(T);
 End;

 Procedure HeaderMgr(L:PItem);
 Var
  Q:PItem;
 Begin
  If L=NIL Then Exit;
  ExpOff:=True;
  Q:=L;
  While Q<>NIL do Begin
   If Not Q^.Off Then ExpOff:=False;
   Q:=Q^.Next;
  End;
  Open('<HeaderManager guiclass="HeaderPanel" testclass="HeaderManager" testname="Gestionnaire d''en-tetes">');
  Open('<collectionProp name="HeaderManager.headers">');
  Q:=L;
  While Q<>NIL do Begin
   SplitAt(PS(Q^.A),':',A,B);
   Open('<elementProp name="" elementType="Header">');
   SProp('Header.name',Trim(A));
   SProp('Header.value',Trim(B));
   Close_('</elementProp>');
   Q:=Q^.Next;
  End;
  Close_('</collectionProp>');
  Close_('</HeaderManager>');
  Ln('<hashTree/>');
  ExpOff:=False;
 End;

 Procedure Timer(K:Byte;D,R:LongInt);
 Begin
  ExpOff:=(K and tkOff)<>0;
  K:=K and $7F;
  Case K of
   tkConstant:Begin
    Open('<ConstantTimer guiclass="ConstantTimerGui" testclass="ConstantTimer" testname="Minuterie constante">');
    SProp('ConstantTimer.delay',IStr(D));
    Close_('</ConstantTimer>');
    Ln('<hashTree/>');
   End;
   tkUniform,tkGaussian:Begin
    If K=tkUniform Then
     Open('<UniformRandomTimer guiclass="UniformRandomTimerGui" testclass="UniformRandomTimer" testname="Minuterie aleatoire uniforme">')
    Else
     Open('<GaussianRandomTimer guiclass="GaussianRandomTimerGui" testclass="GaussianRandomTimer" testname="Minuterie aleatoire gaussienne">');
    SProp('ConstantTimer.delay',IStr(D));
    SProp('RandomTimer.range',IStr(R));
    If K=tkUniform Then Close_('</UniformRandomTimer>')
                   Else Close_('</GaussianRandomTimer>');
    Ln('<hashTree/>');
   End;
  End;
  ExpOff:=False;
 End;

 Procedure WriteAsserts(L:PItem);
 Var
  Q:PItem;
  Field:String;
  Typ:Integer;
 Begin
  Q:=L;
  While Q<>NIL do Begin
   ExpOff:=Q^.Off;
   If Q^.Kind in[akBodyContains,akBodyNotContains,akBodyEquals,akBodyNotEquals,
                 akHeaderContains,akHeaderNotContains,akCodeIs,akCodeIsNot]Then Begin
    Field:='Assertion.response_data';
    Typ:=16;
    Case Q^.Kind of
     akBodyNotContains:Typ:=20;
     akBodyEquals:Typ:=8;
     akBodyNotEquals:Typ:=12;
     akHeaderContains:Field:='Assertion.response_headers';
     akHeaderNotContains:Begin
      Field:='Assertion.response_headers';
      Typ:=20;
     End;
     akCodeIs:Typ:=8;
     akCodeIsNot:Typ:=12;
    End;
    If Q^.Kind in[akCodeIs,akCodeIsNot]Then Field:='Assertion.response_code';
    Open('<ResponseAssertion guiclass="AssertionGui" testclass="ResponseAssertion" testname="Assertion de reponse">');
    Open('<collectionProp name="Asserion.test_strings">');
    SProp('0',PS(Q^.A));
    Close_('</collectionProp>');
    SProp('Assertion.custom_message','');
    SProp('Assertion.test_field',Field);
    BProp('Assertion.assume_success',False);
    Ln('<intProp name="Assertion.test_type">'+IStr(Typ)+'</intProp>');
    Close_('</ResponseAssertion>');
    Ln('<hashTree/>');
   End
    Else
   If Q^.Kind=akMaxDuration Then Begin
    Open('<DurationAssertion guiclass="DurationAssertionGui" testclass="DurationAssertion" testname="Assertion de duree">');
    SProp('DurationAssertion.duration',IStr(Q^.N));
    Close_('</DurationAssertion>');
    Ln('<hashTree/>');
   End
    Else
   If Q^.Kind in[akMinSize,akMaxSize]Then Begin
    Open('<SizeAssertion guiclass="SizeAssertionGui" testclass="SizeAssertion" testname="Assertion de taille">');
    SProp('Assertion.test_field','SizeAssertion.response_network_size');
    SProp('SizeAssertion.size',IStr(Q^.N));
    If Q^.Kind=akMinSize Then Ln('<intProp name="SizeAssertion.operator">5</intProp>')
                         Else Ln('<intProp name="SizeAssertion.operator">6</intProp>');
    Close_('</SizeAssertion>');
    Ln('<hashTree/>');
   End
    Else
   If Q^.Kind=xkBoundary Then Begin
    Open('<BoundaryExtractor guiclass="BoundaryExtractorGui" testclass="BoundaryExtractor" testname="Extracteur">');
    SProp('BoundaryExtractor.useHeaders','false');
    SProp('BoundaryExtractor.refname',PS(Q^.A));
    SProp('BoundaryExtractor.lboundary',PS(Q^.B));
    SProp('BoundaryExtractor.rboundary',PS(Q^.C));
    SProp('BoundaryExtractor.default',PS(Q^.D));
    SProp('BoundaryExtractor.match_number',IStr(Q^.N));
    Close_('</BoundaryExtractor>');
    Ln('<hashTree/>');
   End
    Else
   If Q^.Kind=xkJson Then Begin
    Open('<JSONPostProcessor guiclass="JSONPostProcessorGui" testclass="JSONPostProcessor" testname="Extracteur JSON">');
    SProp('JSONPostProcessor.referenceNames',PS(Q^.A));
    SProp('JSONPostProcessor.jsonPathExprs','$..'+PS(Q^.B));
    SProp('JSONPostProcessor.match_numbers','1');
    SProp('JSONPostProcessor.defaultValues',PS(Q^.D));
    Close_('</JSONPostProcessor>');
    Ln('<hashTree/>');
   End
    Else
   If Q^.Kind=xkHeader Then Begin
    Open('<RegexExtractor guiclass="RegexExtractorGui" testclass="RegexExtractor" testname="Extracteur d''en-tete">');
    SProp('RegexExtractor.useHeaders','true');
    SProp('RegexExtractor.refname',PS(Q^.A));
    SProp('RegexExtractor.regex',PS(Q^.B)+': (.+)');
    SProp('RegexExtractor.template','$1$');
    SProp('RegexExtractor.default',PS(Q^.D));
    SProp('RegexExtractor.match_number','1');
    Close_('</RegexExtractor>');
    Ln('<hashTree/>');
   End;
   Q:=Q^.Next;
  End;
  ExpOff:=False;
 End;

 Procedure CsvConfigs(Grp:Integer);
 Begin
  C:=CsvList;
  While C<>NIL do Begin
   If C^.Group=Grp Then Begin
    ExpOff:=C^.Disabled;
    Open('<CSVDataSet guiclass="TestBeanGUI" testclass="CSVDataSet" testname="Donnees CSV">');
    SProp('filename',C^.FileName);
    SProp('fileEncoding','');
    SProp('variableNames',C^.Names);
    BProp('ignoreFirstLine',False);
    If C^.Delim=#9 Then SProp('delimiter','\t')
                   Else SProp('delimiter',C^.Delim);
    BProp('quotedData',False);
    BProp('recycle',C^.Recycle);
    BProp('stopThread',C^.StopThread);
    SProp('shareMode','shareMode.all');
    Close_('</CSVDataSet>');
    Ln('<hashTree/>');
    ExpOff:=False;
   End;
   C:=C^.Next;
  End;
 End;

Begin
 ExportJMX:=False;
 Assign(F,FileName);
 {$I-}Rewrite(F);{$I+}
 If IOResult<>0 Then Begin
  WriteLn('Impossible de creer ',FileName);
  Exit;
 End;
 Lvl:=0;
 ExpOff:=False;
 Ln('<?xml version="1.0" encoding="UTF-8"?>');
 Open('<jmeterTestPlan version="1.2" properties="5.0" jmeter="5.6.3">');
 Open('<hashTree>');
 Open('<TestPlan guiclass="TestPlanGui" testclass="TestPlan" testname="'+HtmlEsc(PlanName)+'">');
 SProp('TestPlan.comments',PlanComment);
 BProp('TestPlan.functional_mode',False);
 BProp('TestPlan.serialize_threadgroups',SerialGroups);
 Open('<elementProp name="TestPlan.user_defined_variables" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" testname="Variables">');
 Open('<collectionProp name="Arguments.arguments">');
 For I:=1 to VarCount do If VarUser[I]Then Begin
  Open('<elementProp name="'+HtmlEsc(VarNames[I])+'" elementType="Argument">');
  SProp('Argument.name',VarNames[I]);
  SProp('Argument.value',PS(VarDefs[I]));
  SProp('Argument.metadata','=');
  Close_('</elementProp>');
 End;
 Close_('</collectionProp>');
 Close_('</elementProp>');
 Close_('</TestPlan>');
 Open('<hashTree>');
 HeaderMgr(GlobalHeaders);
 If UseCookies Then Begin
  Open('<CookieManager guiclass="CookiePanel" testclass="CookieManager" testname="Gestionnaire de temoins">');
  Ln('<collectionProp name="CookieManager.cookies"/>');
  BProp('CookieManager.clearEachIteration',False);
  Close_('</CookieManager>');
  Ln('<hashTree/>');
 End;
 If BaseUrl<>''Then Begin
  SplitUrlText(BaseUrl,Proto,Host,Port,Path);
  Open('<ConfigTestElement guiclass="HttpDefaultsGui" testclass="ConfigTestElement" testname="Valeurs par defaut HTTP">');
  Open('<elementProp name="HTTPsampler.Arguments" elementType="Arguments" guiclass="HTTPArgumentsPanel" testclass="Arguments" testname="Variables">');
  Ln('<collectionProp name="Arguments.arguments"/>');
  Close_('</elementProp>');
  SProp('HTTPSampler.domain',Host);
  SProp('HTTPSampler.port',Port);
  SProp('HTTPSampler.protocol',Proto);
  SProp('HTTPSampler.connect_timeout',IStr(DefConnTimeout));
  SProp('HTTPSampler.response_timeout',IStr(DefTimeout));
  Close_('</ConfigTestElement>');
  Ln('<hashTree/>');
 End;
 CsvConfigs(0);
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  MatchBlocks(G,False);
  ExpOff:=Disabled;
  Open('<ThreadGroup guiclass="ThreadGroupGui" testclass="ThreadGroup" testname="'+HtmlEsc(Name)+'">');
  Case OnError of
   oeStopThread:SProp('ThreadGroup.on_sample_error','stopthread');
   oeStopTest:SProp('ThreadGroup.on_sample_error','stoptest');
   oeNextLoop:SProp('ThreadGroup.on_sample_error','startnextloop');
   Else SProp('ThreadGroup.on_sample_error','continue');
  End;
  Open('<elementProp name="ThreadGroup.main_controller" elementType="LoopController" guiclass="LoopControlPanel" testclass="LoopController" testname="Boucle">');
  BProp('LoopController.continue_forever',False);
  SProp('LoopController.loops',IStr(Loops));
  Close_('</elementProp>');
  SProp('ThreadGroup.num_threads',IStr(Threads));
  SProp('ThreadGroup.ramp_time',IStr(RampUp));
  BProp('ThreadGroup.scheduler',Duration>0);
  If Duration>0 Then SProp('ThreadGroup.duration',IStr(Duration))
                Else SProp('ThreadGroup.duration','');
  If Delay>0 Then SProp('ThreadGroup.delay',IStr(Delay))
             Else SProp('ThreadGroup.delay','');
  Close_('</ThreadGroup>');
  ExpOff:=False;
  Open('<hashTree>');
  HeaderMgr(Headers);
  Timer(TimerKind,TimerDelay,TimerRange);
  If Throughput<>0 Then Begin
   ExpOff:=Throughput<0;
   Open('<ConstantThroughputTimer guiclass="TestBeanGUI" testclass="ConstantThroughputTimer" testname="Debit constant">');
   Ln('<intProp name="calcMode">2</intProp>');
   Open('<doubleProp>');
   Ln('<name>throughput</name>');
   Ln('<value>'+RStr(Abs(Throughput),1)+'</value>');
   Ln('<savedValue>0.0</savedValue>');
   Close_('</doubleProp>');
   Close_('</ConstantThroughputTimer>');
   Ln('<hashTree/>');
   ExpOff:=False;
  End;
  WriteAsserts(Asserts);
  CsvConfigs(G);
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   ExpOff:=S^.Disabled;
   If IsBlockEnd(S^.Kind)Then Begin
    Close_('</hashTree>');
    Continue;
   End;
   If IsBlockBegin(S^.Kind)Then Begin
    Case S^.Kind of
     skTxBegin:Begin
      Open('<TransactionController guiclass="TransactionControllerGui" testclass="TransactionController" testname="'+
           HtmlEsc(S^.Name)+'">');
      BProp('TransactionController.includeTimers',False);
      Close_('</TransactionController>');
     End;
     skOnce:Begin
      Open('<OnceOnlyController guiclass="OnceOnlyControllerGui" testclass="OnceOnlyController" testname="'+
           HtmlEsc(S^.Name)+'"/>');
      Dec(Lvl);
     End;
     skIf:Begin
      Open('<IfController guiclass="IfControllerPanel" testclass="IfController" testname="'+HtmlEsc(S^.Name)+'">');
      SProp('IfController.condition',PS(S^.Cond));
      BProp('IfController.evaluateAll',False);
      BProp('IfController.useExpression',False);
      Close_('</IfController>');
     End;
     skLoop:Begin
      Open('<LoopController guiclass="LoopControlPanel" testclass="LoopController" testname="'+HtmlEsc(S^.Name)+'">');
      BProp('LoopController.continue_forever',S^.Size<0);
      SProp('LoopController.loops',IStr(S^.Size));
      Close_('</LoopController>');
     End;
     skWhile:Begin
      Open('<WhileController guiclass="WhileControllerGui" testclass="WhileController" testname="'+HtmlEsc(S^.Name)+'">');
      SProp('WhileController.condition',PS(S^.Cond));
      Close_('</WhileController>');
     End;
     Else Begin
      Open('<GenericController guiclass="LogicControllerGui" testclass="GenericController" testname="'+
           HtmlEsc(S^.Name)+'"/>');
      Dec(Lvl);
     End;
    End;
    ExpOff:=False;
    Open('<hashTree>');
    Continue;
   End;
    { Echantillonneur execute une seule fois ou sous condition : il est
      place dans un controleur Une seule fois ou Si }
   Wrap:=0;
   If S^.Once Then Begin
    ExpOff:=False;
    Open('<OnceOnlyController guiclass="OnceOnlyControllerGui" testclass="OnceOnlyController" testname="Une seule fois"/>');
    Dec(Lvl);
    Open('<hashTree>');
    Inc(Wrap);
   End;
   If PS(S^.Cond)<>''Then Begin
    ExpOff:=False;
    Open('<IfController guiclass="IfControllerPanel" testclass="IfController" testname="Si">');
    SProp('IfController.condition',PS(S^.Cond));
    BProp('IfController.evaluateAll',False);
    Close_('</IfController>');
    Open('<hashTree>');
    Inc(Wrap);
   End;
   ExpOff:=S^.Disabled;
   Case S^.Kind of
    skHttp:Begin
     SplitUrlText(PS(S^.Url),Proto,Host,Port,Path);
     Open('<HTTPSamplerProxy guiclass="HttpTestSampleGui" testclass="HTTPSamplerProxy" testname="'+
          HtmlEsc(S^.Name)+'">');
     If PS(S^.Body)<>''Then Begin
      BProp('HTTPSampler.postBodyRaw',True);
      Open('<elementProp name="HTTPsampler.Arguments" elementType="Arguments">');
      Open('<collectionProp name="Arguments.arguments">');
      Open('<elementProp name="" elementType="HTTPArgument">');
      BProp('HTTPArgument.always_encode',False);
      SProp('Argument.value',PS(S^.Body));
      SProp('Argument.metadata','=');
      Close_('</elementProp>');
      Close_('</collectionProp>');
      Close_('</elementProp>');
     End
      Else
     Begin
      Open('<elementProp name="HTTPsampler.Arguments" elementType="Arguments" guiclass="HTTPArgumentsPanel" testclass="Arguments" testname="Variables">');
      Open('<collectionProp name="Arguments.arguments">');
      P:=S^.ParamList;
      While P<>NIL do Begin
       Open('<elementProp name="'+HtmlEsc(PS(P^.A))+'" elementType="HTTPArgument">');
       BProp('HTTPArgument.always_encode',True);
       SProp('Argument.value',PS(P^.B));
       SProp('Argument.metadata','=');
       BProp('HTTPArgument.use_equals',True);
       SProp('Argument.name',PS(P^.A));
       Close_('</elementProp>');
       P:=P^.Next;
      End;
      Close_('</collectionProp>');
      Close_('</elementProp>');
     End;
     SProp('HTTPSampler.domain',Host);
     SProp('HTTPSampler.port',Port);
     SProp('HTTPSampler.protocol',Proto);
     SProp('HTTPSampler.path',Path);
     SProp('HTTPSampler.method',S^.Method);
     BProp('HTTPSampler.follow_redirects',S^.Follow);
     BProp('HTTPSampler.auto_redirects',False);
     BProp('HTTPSampler.use_keepalive',S^.KeepAlive);
     BProp('HTTPSampler.DO_MULTIPART_POST',False);
     If S^.ConnTimeout>0 Then SProp('HTTPSampler.connect_timeout',IStr(S^.ConnTimeout))
                         Else SProp('HTTPSampler.connect_timeout','');
     If S^.Timeout>0 Then SProp('HTTPSampler.response_timeout',IStr(S^.Timeout))
                     Else SProp('HTTPSampler.response_timeout','');
     Close_('</HTTPSamplerProxy>');
    End;
    skTcp:Begin
     SplitAt(PS(S^.Url),':',Host,Port);
     Open('<TCPSampler guiclass="TCPSamplerGui" testclass="TCPSampler" testname="'+HtmlEsc(S^.Name)+'">');
     SProp('TCPSampler.server',Host);
     BProp('TCPSampler.reUseConnection',False);
     SProp('TCPSampler.port',Port);
     BProp('TCPSampler.nodelay',True);
     SProp('TCPSampler.timeout',IStr(S^.Timeout));
     SProp('TCPSampler.request',PS(S^.Params));
     BProp('TCPSampler.closeConnection',True);
     If PS(S^.Expect)<>''Then SProp('TestPlan.comments','PMETER|EXPECT|'+PS(S^.Expect));
     Close_('</TCPSampler>');
    End;
    skExec:Begin
     Open('<SystemSampler guiclass="SystemSamplerGui" testclass="SystemSampler" testname="'+HtmlEsc(S^.Name)+'">');
     BProp('SystemSampler.checkReturnCode',S^.ExitCode>=0);
     SProp('SystemSampler.expectedReturnCode',IStr(MaxL(S^.ExitCode,0)));
     SProp('SystemSampler.command',PS(S^.Url));
     Open('<elementProp name="SystemSampler.arguments" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" testname="Variables">');
     Open('<collectionProp name="Arguments.arguments">');
     If PS(S^.Params)<>''Then Begin
      Open('<elementProp name="" elementType="Argument">');
      SProp('Argument.name','');
      SProp('Argument.value',PS(S^.Params));
      SProp('Argument.metadata','=');
      Close_('</elementProp>');
     End;
     Close_('</collectionProp>');
     Close_('</elementProp>');
     Close_('</SystemSampler>');
    End;
    skPause:Begin
     Open('<TestAction guiclass="TestActionGui" testclass="TestAction" testname="Pause">');
     Ln('<intProp name="ActionProcessor.action">1</intProp>');
     Ln('<intProp name="ActionProcessor.target">0</intProp>');
     SProp('ActionProcessor.duration',IStr(S^.Size));
     Close_('</TestAction>');
    End;
    Else Begin
      { Pas d'equivalent natif dans JMeter : echantillonneur de debogage
        dont le commentaire permet a PMETER de reconstruire l'element }
     Open('<DebugSampler guiclass="TestBeanGUI" testclass="DebugSampler" testname="'+HtmlEsc(S^.Name)+'">');
     BProp('displayJMeterProperties',False);
     BProp('displayJMeterVariables',True);
     BProp('displaySystemProperties',False);
     If S^.Kind=skDns Then SProp('TestPlan.comments','PMETER|DNS|'+PS(S^.Url)) Else
     If S^.Kind=skFile Then SProp('TestPlan.comments','PMETER|FILE|'+PS(S^.Expect)+'|'+IStr(S^.Size)+'|'+PS(S^.Url));
     Close_('</DebugSampler>');
    End;
   End;
   ExpOff:=False;
   Open('<hashTree>');
   HeaderMgr(S^.Headers);
   Timer(S^.TimerKind,S^.TimerDelay,S^.TimerRange);
   WriteAsserts(S^.Asserts);
   WriteAsserts(S^.Extracts);
   Close_('</hashTree>');
   While Wrap>0 do Begin
    Close_('</hashTree>');
    Dec(Wrap);
   End;
  End;
  Close_('</hashTree>');
 End;
  { Recepteurs }
 P:=Listeners;
 While P<>NIL do Begin
  ExpOff:=P^.Off;
  Case P^.Kind of
   lkAggregate:A:='StatVisualizer';
   lkTree:A:='ViewResultsFullVisualizer';
   lkGraph:A:='GraphVisualizer';
   lkWriter:A:='SimpleDataWriter';
   Else A:='SummaryReport';
  End;
  Open('<ResultCollector guiclass="'+A+'" testclass="ResultCollector" testname="'+HtmlEsc(PS(P^.A))+'">');
  BProp('ResultCollector.error_logging',False);
  Open('<objProp>');
  Ln('<name>saveConfig</name>');
  Open('<value class="SampleSaveConfiguration">');
  Ln('<time>true</time>');
  Ln('<latency>true</latency>');
  Ln('<timestamp>true</timestamp>');
  Ln('<success>true</success>');
  Ln('<label>true</label>');
  Ln('<code>true</code>');
  Ln('<message>true</message>');
  Ln('<threadName>true</threadName>');
  Ln('<dataType>true</dataType>');
  Ln('<encoding>false</encoding>');
  Ln('<assertions>true</assertions>');
  Ln('<subresults>true</subresults>');
  Ln('<responseData>false</responseData>');
  Ln('<samplerData>false</samplerData>');
  Ln('<xml>false</xml>');
  Ln('<fieldNames>true</fieldNames>');
  Ln('<responseHeaders>false</responseHeaders>');
  Ln('<requestHeaders>false</requestHeaders>');
  Ln('<responseDataOnError>false</responseDataOnError>');
  Ln('<saveAssertionResultsFailureMessage>true</saveAssertionResultsFailureMessage>');
  Ln('<assertionsResultsToSave>0</assertionsResultsToSave>');
  Ln('<bytes>true</bytes>');
  Ln('<sentBytes>true</sentBytes>');
  Ln('<url>true</url>');
  Ln('<threadCounts>true</threadCounts>');
  Ln('<idleTime>true</idleTime>');
  Ln('<connectTime>true</connectTime>');
  Close_('</value>');
  Close_('</objProp>');
  SProp('filename',PS(P^.B));
  If P^.Kind=lkHtml Then SProp('TestPlan.comments','PMETER|HTML');
  Close_('</ResultCollector>');
  Ln('<hashTree/>');
  P:=P^.Next;
 End;
 ExpOff:=False;
 Close_('</hashTree>');
 Close_('</hashTree>');
 Close_('</jmeterTestPlan>');
 System.Close(F);
 ExportJMX:=True;
End;

{ ====================================================================
  Couche reseau : sockets TCP non bloquants (Winsock 2 sous Windows,
  libc sous Unix), cache DNS, TLS (OpenSSL sous Unix, WinInet sous
  Windows).
  ==================================================================== }

{$IFDEF PMNET}
Var
 PollS:Array[1..MaxVU+16] of TSock;
 PollE:Array[1..MaxVU+16] of Byte;    { 1 = lecture, 2 = ecriture }
 PollR:Array[1..MaxVU+16] of Byte;    { 1 = lecture, 2 = ecriture, 4 = erreur }
 PollV:Array[1..MaxVU+16] of LongInt; { Index de l'unite virtuelle }
 PollN:LongInt;
 NetLastErr:LongInt;
 {$IFDEF WINDOWS}
 WsaData:Array[0..1023] of Byte;
 FdR,FdW,FdE:^TWinFdSet;
 {$ENDIF}

Function NetInit:Boolean;
{$IFDEF UNIX}
Var
 RL:TRLimit;
{$ENDIF}
Begin
 If NetReady Then Begin
  NetInit:=True;
  Exit;
 End;
 {$IFDEF WINDOWS}
  NetInit:=WinWSAStartup($0202,WsaData)=0;
  New(FdR);
  New(FdW);
  New(FdE);
 {$ENDIF}
 {$IFDEF UNIX}
  If CGetRLimit(U_RLIMIT_NOFILE,RL)=0 Then Begin
   If RL.Cur<RL.Max Then Begin
    If RL.Max>65536 Then RL.Cur:=65536
                    Else RL.Cur:=RL.Max;
    CSetRLimit(U_RLIMIT_NOFILE,RL);
   End;
  End;
  New(PollArr);
  NetInit:=True;
 {$ENDIF}
 NetReady:=True;
 DnsCount:=0;
End;

Function NetGetError:LongInt;
Begin
 {$IFDEF WINDOWS}
  NetGetError:=WinWSAGetLastError;
 {$ELSE}
  NetGetError:=CErrnoLocation^;
 {$ENDIF}
End;

 { Nom d'exception a la maniere de JMeter et message en francais }
Procedure NetErrDesc(E:LongInt;Var Cls,Msg:String);
Begin
 Cls:='SocketException';
 Msg:='Erreur de communication (code '+IStr(E)+')';
 {$IFDEF WINDOWS}
 Case E of
  10061:Begin Cls:='ConnectException'; Msg:='Connexion refusee'; End;
  10060:Begin Cls:='ConnectException'; Msg:='Delai de connexion depasse'; End;
  10065,10051:Begin Cls:='NoRouteToHostException'; Msg:='Hote ou reseau inaccessible'; End;
  10054:Begin Cls:='SocketException'; Msg:='Connexion reinitialisee par le serveur'; End;
  10053:Begin Cls:='SocketException'; Msg:='Connexion interrompue'; End;
  10049:Begin Cls:='BindException'; Msg:='Adresse non disponible'; End;
  12002:Begin Cls:='SocketTimeoutException'; Msg:='Delai d''attente depasse'; End;
  12007:Begin Cls:='UnknownHostException'; Msg:='Nom d''hote introuvable'; End;
  12029:Begin Cls:='ConnectException'; Msg:='Connexion impossible'; End;
  12030:Begin Cls:='SocketException'; Msg:='Connexion interrompue'; End;
  12152:Begin Cls:='NoHttpResponseException'; Msg:='Reponse invalide du serveur'; End;
  12157,12175:Begin Cls:='SSLException'; Msg:='Erreur de canal securise (TLS)'; End;
 End;
 {$ELSE}
 Case E of
  111,61:Begin Cls:='ConnectException'; Msg:='Connexion refusee'; End;
  110,60:Begin Cls:='ConnectException'; Msg:='Delai de connexion depasse'; End;
  113,101,65,51:Begin Cls:='NoRouteToHostException'; Msg:='Hote ou reseau inaccessible'; End;
  104,54:Begin Cls:='SocketException'; Msg:='Connexion reinitialisee par le serveur'; End;
  32:Begin Cls:='SocketException'; Msg:='Connexion fermee par le serveur (broken pipe)'; End;
  24:Begin Cls:='SocketException'; Msg:='Trop de fichiers ouverts'; End;
 End;
 {$ENDIF}
End;

Function IsDottedIP(Const S:String):Boolean;
Var
 I,Dots:Integer;
Begin
 Dots:=0;
 IsDottedIP:=False;
 If S=''Then Exit;
 For I:=1 to Length(S)do Begin
  If S[I]='.'Then Inc(Dots) Else
  If Not(S[I]in['0'..'9'])Then Exit;
 End;
 IsDottedIP:=Dots=3;
End;

 { Resolution DNS avec cache (UseCache=False pour l'echantillonneur DNS) }
Function NetResolve(Const Host:String;Var Addr:LongWord;UseCache:Boolean):Boolean;
Var
 Z:Array[0..255] of Char;
 I:Integer;
 {$IFDEF WINDOWS}
 HE:PWinHostEnt;
 {$ELSE}
 HE:PUnixHostEnt;
 {$ENDIF}
 P:PChar;
Begin
 NetResolve:=False;
 If UseCache Then For I:=1 to DnsCount do If DnsName[I]=Host Then Begin
  Addr:=DnsAddr[I];
  NetResolve:=True;
  Exit;
 End;
 For I:=1 to Length(Host)do Z[I-1]:=Host[I];
 Z[Length(Host)]:=#0;
 If IsDottedIP(Host)Then Begin
  {$IFDEF WINDOWS}
   Addr:=WinInetAddr(@Z);
  {$ELSE}
   Addr:=CInetAddr(@Z);
  {$ENDIF}
 End
  Else
 Begin
  {$IFDEF WINDOWS}
   HE:=WinGetHostByName(@Z);
  {$ELSE}
   HE:=CGetHostByName(@Z);
  {$ENDIF}
  If(HE=NIL)or(HE^.AddrList=NIL)or(HE^.AddrList^=NIL)Then Exit;
  P:=HE^.AddrList^;
  Move(P^,Addr,4);
 End;
 If UseCache Then Begin
  If DnsCount<MaxDnsCache Then Inc(DnsCount);
  DnsName[DnsCount]:=Host;
  DnsAddr[DnsCount]:=Addr;
 End;
 NetResolve:=True;
End;

Function SwapPort(P:Word):Word;
Begin
 {$IFDEF ENDIAN_BIG}
  SwapPort:=P;
 {$ELSE}
  SwapPort:=Swap(P);
 {$ENDIF}
End;

 { Ouverture d'un socket non bloquant et debut de la connexion.
   Retourne 1 si connecte, 0 si en cours, -1 en cas d'erreur. }
Function NetOpen(Addr:LongWord;Port:Word;Var S:TSock):Integer;
Var
 SA:Record
  Family,Port:Word;
  Addr:LongWord;
  Zero:Array[0..7] of Byte;
 End;
 R,One:LongInt;
 {$IFDEF WINDOWS}
 Arg:LongWord;
 {$ELSE}
 Fl:LongInt;
 {$ENDIF}
Begin
 NetOpen:=-1;
 FillChar(SA,SizeOf(SA),0);
 {$IFDEF BSD}
  SA.Family:=$0210;
 {$ELSE}
  SA.Family:=2;
 {$ENDIF}
 SA.Port:=SwapPort(Port);
 SA.Addr:=Addr;
 One:=1;
 {$IFDEF WINDOWS}
  S:=WinSocket(2,1,6);
  If S=-1 Then Begin
   NetLastErr:=NetGetError;
   Exit;
  End;
  Arg:=1;
  WinIoctlSocket(S,$8004667E,Arg);
  WinSetSockOpt(S,6,1,One,4);
  R:=WinConnect(S,SA,16);
  If R=0 Then NetOpen:=1 Else Begin
   NetLastErr:=NetGetError;
   If NetLastErr=10035 Then NetOpen:=0
    Else
   Begin
    WinCloseSocket(S);
    S:=-1;
   End;
  End;
 {$ELSE}
  S:=CSocket(2,1,0);
  If S<0 Then Begin
   NetLastErr:=NetGetError;
   S:=-1;
   Exit;
  End;
  Fl:=CFcntl(S,U_F_GETFL,0);
  CFcntl(S,U_F_SETFL,Fl or U_O_NONBLOCK);
  CSetSockOpt(S,6,1,One,4);
  R:=CConnect(S,SA,16);
  If R=0 Then NetOpen:=1 Else Begin
   NetLastErr:=NetGetError;
   If(NetLastErr=U_EINPROGRESS)or(NetLastErr=U_EAGAIN)or(NetLastErr=U_EINTR)Then NetOpen:=0
    Else
   Begin
    CClose(S);
    S:=-1;
   End;
  End;
 {$ENDIF}
End;

 { Resultat d'une connexion non bloquante (0 = succes) }
Function NetSockError(S:TSock):LongInt;
Var
 E:LongInt;
 {$IFDEF WINDOWS}
 L:LongInt;
 {$ELSE}
 L:LongWord;
 {$ENDIF}
Begin
 E:=0;
 L:=4;
 {$IFDEF WINDOWS}
  If WinGetSockOpt(S,$FFFF,$1007,E,L)<>0 Then E:=NetGetError;
 {$ELSE}
  If CGetSockOpt(S,U_SOL_SOCKET,U_SO_ERROR,E,L)<>0 Then E:=NetGetError;
 {$ENDIF}
 NetSockError:=E;
End;

 { >=0 : octets envoyes ; -1 : reessayer ; -2 : erreur }
Function NetSend(S:TSock;Buf:Pointer;Len:LongInt):LongInt;
Var
 R:LongInt;
Begin
 {$IFDEF WINDOWS}
  R:=WinSend(S,Buf^,Len,0);
  If R<0 Then Begin
   NetLastErr:=NetGetError;
   If NetLastErr=10035 Then R:=-1
                       Else R:=-2;
  End;
 {$ELSE}
  R:=CSend(S,Buf^,Len,0);
  If R<0 Then Begin
   NetLastErr:=NetGetError;
   If(NetLastErr=U_EAGAIN)or(NetLastErr=U_EINTR)Then R:=-1
                                                Else R:=-2;
  End;
 {$ENDIF}
 NetSend:=R;
End;

 { >0 : octets recus ; 0 : connexion fermee ; -1 : reessayer ; -2 : erreur }
Function NetRecv(S:TSock;Buf:Pointer;Len:LongInt):LongInt;
Var
 R:LongInt;
Begin
 {$IFDEF WINDOWS}
  R:=WinRecv(S,Buf^,Len,0);
  If R<0 Then Begin
   NetLastErr:=NetGetError;
   If NetLastErr=10035 Then R:=-1
                       Else R:=-2;
  End;
 {$ELSE}
  R:=CRecv(S,Buf^,Len,0);
  If R<0 Then Begin
   NetLastErr:=NetGetError;
   If(NetLastErr=U_EAGAIN)or(NetLastErr=U_EINTR)Then R:=-1
                                                Else R:=-2;
  End;
 {$ENDIF}
 NetRecv:=R;
End;

Procedure NetClose(Var S:TSock);
Begin
 If S=-1 Then Exit;
 {$IFDEF WINDOWS}
  WinCloseSocket(S);
 {$ELSE}
  CClose(S);
 {$ENDIF}
 S:=-1;
End;

Procedure PollClear;
Begin
 PollN:=0;
End;

Procedure PollAdd(S:TSock;Ev:Byte;VIdx:LongInt);
Begin
 If PollN>=MaxVU+16 Then Exit;
 Inc(PollN);
 PollS[PollN]:=S;
 PollE[PollN]:=Ev;
 PollR[PollN]:=0;
 PollV[PollN]:=VIdx;
End;

 { Attente d'evenements sur les sockets inscrits }
Function NetPoll(TimeoutMs:LongInt):LongInt;
Var
 I:LongInt;
 {$IFDEF WINDOWS}
 J:LongInt;
 TV:TWinTimeVal;
 R:LongInt;
 {$ENDIF}
Begin
 NetPoll:=0;
 If TimeoutMs<0 Then TimeoutMs:=0;
 If PollN=0 Then Begin
  SleepMs(TimeoutMs);
  Exit;
 End;
 {$IFDEF WINDOWS}
  FdR^.Count:=0;
  FdW^.Count:=0;
  FdE^.Count:=0;
  For I:=1 to PollN do Begin
   If(PollE[I]and 1)<>0 Then Begin
    FdR^.Arr[FdR^.Count]:=PollS[I];
    Inc(FdR^.Count);
   End;
   If(PollE[I]and 2)<>0 Then Begin
    FdW^.Arr[FdW^.Count]:=PollS[I];
    Inc(FdW^.Count);
    FdE^.Arr[FdE^.Count]:=PollS[I];
    Inc(FdE^.Count);
   End;
  End;
  TV.Sec:=TimeoutMs div 1000;
  TV.USec:=(TimeoutMs mod 1000)*1000;
  R:=WinSelect(0,FdR,FdW,FdE,@TV);
  If R<=0 Then Exit;
  For I:=1 to PollN do Begin
   For J:=0 to LongInt(FdR^.Count)-1 do If FdR^.Arr[J]=PollS[I]Then PollR[I]:=PollR[I]or 1;
   For J:=0 to LongInt(FdW^.Count)-1 do If FdW^.Arr[J]=PollS[I]Then PollR[I]:=PollR[I]or 2;
   For J:=0 to LongInt(FdE^.Count)-1 do If FdE^.Arr[J]=PollS[I]Then PollR[I]:=PollR[I]or 6;
  End;
  NetPoll:=R;
 {$ELSE}
  For I:=1 to PollN do Begin
   PollArr^[I-1].Fd:=PollS[I];
   PollArr^[I-1].Events:=0;
   If(PollE[I]and 1)<>0 Then PollArr^[I-1].Events:=PollArr^[I-1].Events or POLLIN;
   If(PollE[I]and 2)<>0 Then PollArr^[I-1].Events:=PollArr^[I-1].Events or POLLOUT;
   PollArr^[I-1].REvents:=0;
  End;
  If CPoll(PollArr,PollN,TimeoutMs)<=0 Then Exit;
  For I:=1 to PollN do With PollArr^[I-1]do Begin
   If(REvents and(POLLIN or POLLHUP or POLLERR))<>0 Then PollR[I]:=PollR[I]or 1;
   If(REvents and POLLOUT)<>0 Then PollR[I]:=PollR[I]or 2;
   If(REvents and POLLERR)<>0 Then PollR[I]:=PollR[I]or 4;
   If(REvents and POLLHUP)<>0 Then PollR[I]:=PollR[I]or 2;
  End;
  NetPoll:=1;
 {$ENDIF}
End;

{$IFDEF UNIX}
 { Chargement dynamique d'OpenSSL (libssl) }
Function TlsLoad:Boolean;
Var
 H:Pointer;
 InitSsl:TSslInitSsl;
 LibInit:TSslLibInit;
 Method:TSslMethod;
 CtxNew:TSslCtxNew;
Begin
 TlsLoad:=SslLoaded;
 If SslTried Then Exit;
 SslTried:=True;
 H:=CDlOpen('libssl.so.3',2);
 If H=NIL Then H:=CDlOpen('libssl.so.1.1',2);
 If H=NIL Then H:=CDlOpen('libssl.so',2);
 If H=NIL Then H:=CDlOpen('libssl.dylib',2);
 If H=NIL Then Exit;
 Pointer(InitSsl):=CDlSym(H,'OPENSSL_init_ssl');
 Pointer(LibInit):=CDlSym(H,'SSL_library_init');
 Pointer(Method):=CDlSym(H,'TLS_client_method');
 If Pointer(Method)=NIL Then Pointer(Method):=CDlSym(H,'SSLv23_client_method');
 Pointer(CtxNew):=CDlSym(H,'SSL_CTX_new');
 Pointer(SslNewFn):=CDlSym(H,'SSL_new');
 Pointer(SslSetFdFn):=CDlSym(H,'SSL_set_fd');
 Pointer(SslCtrlFn):=CDlSym(H,'SSL_ctrl');
 Pointer(SslConnectFn):=CDlSym(H,'SSL_connect');
 Pointer(SslGetErrorFn):=CDlSym(H,'SSL_get_error');
 Pointer(SslWriteFn):=CDlSym(H,'SSL_write');
 Pointer(SslReadFn):=CDlSym(H,'SSL_read');
 Pointer(SslShutdownFn):=CDlSym(H,'SSL_shutdown');
 Pointer(SslFreeFn):=CDlSym(H,'SSL_free');
 If(Pointer(Method)=NIL)or(Pointer(CtxNew)=NIL)or(Pointer(SslNewFn)=NIL)or
   (Pointer(SslSetFdFn)=NIL)or(Pointer(SslConnectFn)=NIL)or(Pointer(SslGetErrorFn)=NIL)or
   (Pointer(SslWriteFn)=NIL)or(Pointer(SslReadFn)=NIL)or(Pointer(SslFreeFn)=NIL)Then Exit;
 If Pointer(InitSsl)<>NIL Then InitSsl(0,NIL) Else
 If Pointer(LibInit)<>NIL Then LibInit();
 SslCtx:=CtxNew(Method());
 If SslCtx=NIL Then Exit;
 SslLoaded:=True;
 TlsLoad:=True;
End;
{$ENDIF}

{$IFDEF WINDOWS}
 { Ouverture de la session WinInet partagee par les fils d'execution }
Function WinInetSession:Boolean;
Var
 Z:Array[0..127] of Char;
 S:String;
 I:Integer;
 V:LongWord;
Begin
 If WinInet<>0 Then Begin
  WinInetSession:=True;
  Exit;
 End;
 If ProxyHost<>''Then Begin
  S:=ProxyHost+':'+IStr(ProxyPort);
  For I:=1 to Length(S)do Z[I-1]:=S[I];
  Z[Length(S)]:=#0;
  WinInet:=WinInternetOpenA('PMETER/2.00',INTERNET_OPEN_TYPE_PROXY,@Z,NIL,0);
 End
  Else
 WinInet:=WinInternetOpenA('PMETER/2.00',INTERNET_OPEN_TYPE_PRECONFIG,NIL,NIL,0);
 V:=MaxVU;
 WinInternetSetOptionA(0,73,@V,4);
 WinInternetSetOptionA(0,74,@V,4);
 WinInetSession:=WinInet<>0;
End;

 { Fil d'execution d'une requete HTTPS. N'utilise aucune routine de la
   bibliotheque d'execution Pascal. }
Function WinHttpsWorker(Param:Pointer):LongWord;stdcall;
Var
 R:PWinReq;
 HConn,HReq:TWinHandle;
 Flags,SecFlags,Len,Idx,Rd,TOut,I:LongWord;
 Buf:Array[0..8191] of Byte;
Begin
 R:=PWinReq(Param);
 R^.Ok:=False;
 R^.Err:=0;
 R^.Status:=0;
 R^.RawHdrLen:=0;
 R^.RespLen:=0;
 R^.RespTotal:=0;
 WinQueryPerformanceCounter(R^.TStart);
 R^.TSent:=R^.TStart;
 HConn:=WinInternetConnectA(WinInet,@R^.Host,R^.Port,NIL,NIL,INTERNET_SERVICE_HTTP,0,0);
 If HConn=0 Then R^.Err:=WinGetLastError
  Else
 Begin
  Flags:=INTERNET_FLAG_RELOAD or INTERNET_FLAG_NO_CACHE_WRITE or INTERNET_FLAG_PRAGMA_NOCACHE or
         INTERNET_FLAG_NO_AUTO_REDIRECT or INTERNET_FLAG_NO_COOKIES or
         INTERNET_FLAG_KEEP_CONNECTION or INTERNET_FLAG_IGNORE_CERT_CN_INVALID or
         INTERNET_FLAG_IGNORE_CERT_DATE_INVALID;
  If R^.Secure Then Flags:=Flags or INTERNET_FLAG_SECURE;
  HReq:=WinHttpOpenRequestA(HConn,@R^.Verb,@R^.Obj,'HTTP/1.1',NIL,NIL,Flags,0);
  If HReq=0 Then R^.Err:=WinGetLastError
   Else
  Begin
   SecFlags:=SECURITY_FLAG_IGNORE_REVOCATION or SECURITY_FLAG_IGNORE_UNKNOWN_CA or
             SECURITY_FLAG_IGNORE_WRONG_USAGE or INTERNET_FLAG_IGNORE_CERT_CN_INVALID or
             INTERNET_FLAG_IGNORE_CERT_DATE_INVALID;
   WinInternetSetOptionA(HReq,INTERNET_OPTION_SECURITY_FLAGS,@SecFlags,4);
   TOut:=R^.Timeout;
   WinInternetSetOptionA(HReq,INTERNET_OPTION_CONNECT_TIMEOUT,@TOut,4);
   WinInternetSetOptionA(HReq,INTERNET_OPTION_SEND_TIMEOUT,@TOut,4);
   WinInternetSetOptionA(HReq,INTERNET_OPTION_RECEIVE_TIMEOUT,@TOut,4);
   If WinHttpSendRequestA(HReq,@R^.Headers,R^.HeadersLen,R^.Body,R^.BodyLen)Then Begin
    WinQueryPerformanceCounter(R^.TSent);
    Len:=4;
    Idx:=0;
    WinHttpQueryInfoA(HReq,HTTP_QUERY_STATUS_CODE or HTTP_QUERY_FLAG_NUMBER,@R^.Status,Len,Idx);
    Len:=SizeOf(R^.RawHdr)-1;
    Idx:=0;
    If WinHttpQueryInfoA(HReq,HTTP_QUERY_RAW_HEADERS_CRLF,@R^.RawHdr,Len,Idx)Then
     R^.RawHdrLen:=Len;
    R^.Ok:=True;
    Repeat
     Rd:=0;
     If Not WinInternetReadFile(HReq,@Buf,SizeOf(Buf),Rd)Then Begin
      R^.Err:=WinGetLastError;
      R^.Ok:=False;
      Break;
     End;
     If Rd=0 Then Break;
     I:=0;
     While(I<Rd)and(R^.RespLen<R^.RespCap)do Begin
      R^.Resp^[R^.RespLen]:=Buf[I];
      Inc(R^.RespLen);
      Inc(I);
     End;
     Inc(R^.RespTotal,Rd);
    Until False;
   End
    Else
   R^.Err:=WinGetLastError;
   WinInternetCloseHandle(HReq);
  End;
  WinInternetCloseHandle(HConn);
 End;
 WinQueryPerformanceCounter(R^.TEnd);
 WinInterlockedExchange(R^.Done,1);
 WinHttpsWorker:=0;
End;
{$ENDIF}

{$ENDIF}

{ ====================================================================
  Moteur d'execution : echantillonneurs, assertions, extracteurs et
  ordonnanceur des unites virtuelles (threads JMeter).
  ==================================================================== }

Function MemPosFrom(Buf:PByteArr;Len,Start:LongInt;Const Pat:String):LongInt;
Var
 I,J:LongInt;
 Ok:Boolean;
Begin
 MemPosFrom:=-1;
 If(Buf=NIL)or(Length(Pat)=0)Then Exit;
 If Start<0 Then Start:=0;
 For I:=Start to Len-Length(Pat)do Begin
  If Buf^[I]=Ord(Pat[1])Then Begin
   Ok:=True;
   For J:=2 to Length(Pat)do If Buf^[I+J-1]<>Ord(Pat[J])Then Begin
    Ok:=False;
    Break;
   End;
   If Ok Then Begin
    MemPosFrom:=I;
    Exit;
   End;
  End;
 End;
End;

Procedure EnsureHdr(V:PVU);
Begin
 If V^.HdrBuf=NIL Then GetMem(V^.HdrBuf,HdrCap);
End;

Procedure EnsureBody(V:PVU);
Begin
 If V^.BodyBuf=NIL Then GetMem(V^.BodyBuf,BodyCap);
End;

Procedure FreeBuffers(V:PVU);
Begin
 If V^.ReqBuf<>NIL Then FreeMem(V^.ReqBuf,V^.ReqCap);
 V^.ReqBuf:=NIL;
 V^.ReqCap:=0;
 If V^.HdrBuf<>NIL Then FreeMem(V^.HdrBuf,HdrCap);
 V^.HdrBuf:=NIL;
 If V^.BodyBuf<>NIL Then FreeMem(V^.BodyBuf,BodyCap);
 V^.BodyBuf:=NIL;
End;

Procedure StoreBody(V:PVU;P:PByteArr;Len:LongInt);
Var
 N:LongInt;
Begin
 If Len<=0 Then Exit;
 If Not Steps[V^.StepIdx]^.NeedBody Then Exit;
 EnsureBody(V);
 N:=Len;
 If V^.BodyLen+N>BodyCap Then N:=BodyCap-V^.BodyLen;
 If N>0 Then Begin
  Move(P^,V^.BodyBuf^[V^.BodyLen],N);
  Inc(V^.BodyLen,N);
 End;
End;

Procedure CloseConn(V:PVU);
Begin
 {$IFDEF PMNET}
  {$IFDEF UNIX}
   If V^.Ssl<>NIL Then Begin
    If Pointer(SslShutdownFn)<>NIL Then SslShutdownFn(V^.Ssl);
    SslFreeFn(V^.Ssl);
    V^.Ssl:=NIL;
   End;
  {$ENDIF}
  NetClose(V^.Sock);
 {$ENDIF}
 V^.Sock:=-1;
 V^.Connected:=False;
 V^.ConnHost:='';
End;

{ -------------------------------------------------------------------
  Assertions et extracteurs
  ------------------------------------------------------------------- }

Function CodeMatch(Code:Word;Const Pat:String):Boolean;
Var
 C,T:String;
 I,J:Integer;
 Ok:Boolean;
Begin
 CodeMatch:=False;
 C:=IStr(Code);
 T:='';
 For I:=1 to Length(Pat)+1 do Begin
  If(I>Length(Pat))or(Pat[I]in[',',';',' ','|'])Then Begin
   If T<>''Then Begin
    If Length(T)=Length(C)Then Begin
     Ok:=True;
     For J:=1 to Length(T)do If Not(UpCase(T[J])='X')and(T[J]<>C[J])Then Ok:=False;
     If Ok Then Begin
      CodeMatch:=True;
      Exit;
     End;
    End;
    T:='';
   End;
  End
   Else
  T:=T+Pat[I];
 End;
End;

Function CheckAsserts(V:PVU;L:PItem;Code:Word;Elapsed,Size:LongInt;
                      Var Fail:String;Var HasCode:Boolean):Boolean;
Var
 T:String;
 Ok,Res:Boolean;
 Msg:String;
Begin
 Res:=True;
 While L<>NIL do Begin
  If L^.Off Then Begin
   L:=L^.Next;
   Continue;
  End;
  Ok:=True;
  Msg:='';
  T:=Subst(V,PS(L^.A));
  Case L^.Kind of
   akCodeIs:Begin
    HasCode:=True;
    If Not CodeMatch(Code,T)Then Begin
     Ok:=False;
     Msg:='Le code de reponse '+IStr(Code)+' ne correspond pas a ['+T+']';
    End;
   End;
   akCodeIsNot:Begin
    HasCode:=True;
    If CodeMatch(Code,T)Then Begin
     Ok:=False;
     Msg:='Le code de reponse '+IStr(Code)+' est interdit ['+T+']';
    End;
   End;
   akBodyContains:If MemPos(V^.BodyBuf,V^.BodyLen,T)<0 Then Begin
    Ok:=False;
    Msg:='Texte attendu introuvable : '+T;
   End;
   akBodyNotContains:If MemPos(V^.BodyBuf,V^.BodyLen,T)>=0 Then Begin
    Ok:=False;
    Msg:='Texte interdit present : '+T;
   End;
   akBodyEquals:If(V^.BodyLen<>Length(T))or((Length(T)>0)and(MemPos(V^.BodyBuf,V^.BodyLen,T)<>0))Then Begin
    Ok:=False;
    Msg:='La reponse differe de : '+T;
   End;
   akBodyNotEquals:If(V^.BodyLen=Length(T))and((Length(T)=0)or(MemPos(V^.BodyBuf,V^.BodyLen,T)=0))Then Begin
    Ok:=False;
    Msg:='La reponse ne doit pas egaler : '+T;
   End;
   akHeaderContains:If MemPosCI(V^.HdrBuf,V^.HdrLen,T)<0 Then Begin
    Ok:=False;
    Msg:='En-tete attendu introuvable : '+T;
   End;
   akHeaderNotContains:If MemPosCI(V^.HdrBuf,V^.HdrLen,T)>=0 Then Begin
    Ok:=False;
    Msg:='En-tete interdit present : '+T;
   End;
   akMaxDuration:If Elapsed>L^.N Then Begin
    Ok:=False;
    Msg:='Duree de '+IStr(Elapsed)+' ms superieure a '+IStr(L^.N)+' ms';
   End;
   akMinSize:If Size<L^.N Then Begin
    Ok:=False;
    Msg:='Taille de '+IStr(Size)+' octets inferieure a '+IStr(L^.N);
   End;
   akMaxSize:If Size>L^.N Then Begin
    Ok:=False;
    Msg:='Taille de '+IStr(Size)+' octets superieure a '+IStr(L^.N);
   End;
  End;
  If Not Ok Then Begin
   If Res and(Fail='')Then Fail:=Msg;
   Res:=False;
  End;
  L:=L^.Next;
 End;
 CheckAsserts:=Res;
End;

 { Extraction entre deux bornes (Boundary Extractor) }
Function ExtractBoundary(Buf:PByteArr;Len:LongInt;Const Left,Right:String;
                         Nth:LongInt;Var Value:String):Boolean;
Var
 P,Q,E,Count:LongInt;
Begin
 ExtractBoundary:=False;
 Value:='';
 If(Buf=NIL)or(Len=0)Then Exit;
 If Nth<1 Then Nth:=1;
 Count:=0;
 P:=0;
 While True do Begin
  If Left=''Then Q:=P
            Else Q:=MemPosFrom(Buf,Len,P,Left);
  If Q<0 Then Exit;
  Q:=Q+Length(Left);
  If Right=''Then Begin
   E:=Q;
   While(E<Len)and Not(Buf^[E]in[10,13])do Inc(E);
  End
   Else
  Begin
   E:=MemPosFrom(Buf,Len,Q,Right);
   If E<0 Then Exit;
  End;
  Inc(Count);
  If Count=Nth Then Begin
   Value:=MemStr(Buf,Q,E-Q);
   ExtractBoundary:=True;
   Exit;
  End;
  P:=E+Length(Right);
  If(Left='')or(P>=Len)Then Exit;
 End;
End;

 { Extraction simple d'un champ JSON par son nom }
Function ExtractJson(Buf:PByteArr;Len:LongInt;Const Key:String;Var Value:String):Boolean;
Var
 P:LongInt;
 C:Char;
 Esc:Boolean;
Begin
 ExtractJson:=False;
 Value:='';
 If(Buf=NIL)or(Key='')Then Exit;
 P:=MemPos(Buf,Len,'"'+Key+'"');
 If P<0 Then Exit;
 P:=P+Length(Key)+2;
 While(P<Len)and(Chr(Buf^[P])in[' ',#9,#13,#10])do Inc(P);
 If(P>=Len)or(Chr(Buf^[P])<>':')Then Exit;
 Inc(P);
 While(P<Len)and(Chr(Buf^[P])in[' ',#9,#13,#10])do Inc(P);
 If P>=Len Then Exit;
 If Chr(Buf^[P])='"'Then Begin
  Inc(P);
  Esc:=False;
  While(P<Len)and(Length(Value)<255)do Begin
   C:=Chr(Buf^[P]);
   If Esc Then Begin
    Case C of
     'n':Value:=Value+#10;
     'r':Value:=Value+#13;
     't':Value:=Value+#9;
     Else Value:=Value+C;
    End;
    Esc:=False;
   End
    Else
   If C='\'Then Esc:=True Else
   If C='"'Then Break
           Else Value:=Value+C;
   Inc(P);
  End;
 End
  Else
 Begin
  While(P<Len)and Not(Chr(Buf^[P])in[',','}',']',' ',#13,#10,#9])and(Length(Value)<255)do Begin
   Value:=Value+Chr(Buf^[P]);
   Inc(P);
  End;
 End;
 ExtractJson:=True;
End;

Function ExtractHeader(V:PVU;Const Name:String;Var Value:String):Boolean;
Var
 P,E:LongInt;
Begin
 ExtractHeader:=False;
 Value:='';
 P:=MemPosCI(V^.HdrBuf,V^.HdrLen,#10+Name+':');
 If P<0 Then Exit;
 P:=P+Length(Name)+2;
 E:=P;
 While(E<V^.HdrLen)and Not(V^.HdrBuf^[E]in[10,13])do Inc(E);
 Value:=Trim(MemStr(V^.HdrBuf,P,E-P));
 ExtractHeader:=True;
End;

Procedure RunExtractors(V:PVU;L:PItem);
Var
 Value:String;
 Found:Boolean;
Begin
 While L<>NIL do Begin
  If L^.Off Then Begin
   L:=L^.Next;
   Continue;
  End;
  Case L^.Kind of
   xkBoundary:Found:=ExtractBoundary(V^.BodyBuf,V^.BodyLen,Subst(V,PS(L^.B)),Subst(V,PS(L^.C)),L^.N,Value);
   xkJson:Found:=ExtractJson(V^.BodyBuf,V^.BodyLen,PS(L^.B),Value);
   xkHeader:Found:=ExtractHeader(V,PS(L^.B),Value);
   Else Found:=True;
  End;
  If Not Found Then Value:=Subst(V,PS(L^.D));
  If L^.Kind in[xkBoundary,xkJson,xkHeader]Then SetVUVar(V,PS(L^.A),Value);
  L:=L^.Next;
 End;
End;

{ -------------------------------------------------------------------
  Gestion des temoins (Cookie Manager)
  ------------------------------------------------------------------- }

Procedure CookieSet(V:PVU;Const SetCookie:String);
Var
 Pair,Name,Cur,Item,NewList,IName:String;
 P:Integer;
Begin
 P:=Pos(';',SetCookie);
 If P>0 Then Pair:=Trim(Copy(SetCookie,1,P-1))
        Else Pair:=Trim(SetCookie);
 P:=Pos('=',Pair);
 If P=0 Then Exit;
 Name:=Trim(Copy(Pair,1,P-1));
 Cur:=PS(V^.Cookies);
 NewList:='';
 While Cur<>''do Begin
  P:=Pos(';',Cur);
  If P>0 Then Begin
   Item:=Trim(Copy(Cur,1,P-1));
   Delete(Cur,1,P);
  End
   Else
  Begin
   Item:=Trim(Cur);
   Cur:='';
  End;
  IName:=Copy(Item,1,Pos('=',Item)-1);
  If(Item<>'')and(IName<>Name)Then Begin
   If NewList<>''Then NewList:=NewList+'; ';
   NewList:=NewList+Item;
  End;
 End;
 If(Copy(Pair,P+1,255)<>'')and(Pos('MAX-AGE=0',UpStr(SetCookie))=0)Then Begin
  If NewList<>''Then NewList:=NewList+'; ';
  NewList:=NewList+Pair;
 End;
 SetPStr(V^.Cookies,NewList);
End;

{ -------------------------------------------------------------------
  Construction des requetes HTTP
  ------------------------------------------------------------------- }

Function ParseUrl(U:String;Var Tls:Boolean;Var Host:String;Var Port:Word;Var Path:String):Boolean;
Var
 P,Q:Integer;
 HP,L:String;
Begin
 ParseUrl:=False;
 U:=Trim(U);
 P:=Pos('#',U);
 If P>0 Then U:=Copy(U,1,P-1);
 L:=LoStr(Copy(U,1,8));
 Tls:=False;
 If StartsWith(L,'https://')Then Begin
  Tls:=True;
  Delete(U,1,8);
 End
  Else
 If StartsWith(L,'http://')Then Delete(U,1,7) Else
 If Pos('://',U)>0 Then Exit;
 P:=Pos('/',U);
 Q:=Pos('?',U);
 If(Q>0)and((P=0)or(Q<P))Then P:=Q;
 If P>0 Then Begin
  HP:=Copy(U,1,P-1);
  Path:=Copy(U,P,255);
  If Path[1]='?'Then Path:='/'+Path;
 End
  Else
 Begin
  HP:=U;
  Path:='/';
 End;
 P:=Pos('@',HP);
 If P>0 Then Delete(HP,1,P);
 P:=Pos(':',HP);
 If P>0 Then Begin
  Host:=Copy(HP,1,P-1);
  Port:=StrToLong(Copy(HP,P+1,10),0);
  If Port=0 Then Exit;
 End
  Else
 Begin
  Host:=HP;
  If Tls Then Port:=443
         Else Port:=80;
 End;
 For P:=1 to Length(Path)do If Path[P]=' 'Then Path[P]:='+';
 ParseUrl:=Host<>'';
End;

Function IsBodyMethod(Const M:String):Boolean;
Begin
 IsBodyMethod:=(M='POST')or(M='PUT')or(M='PATCH');
End;

 { URL complete d'un echantillonneur HTTP (avec URL par defaut et
   parametres). Les parametres vont dans le corps pour POST/PUT/PATCH. }
Function StepUrl(V:PVU;S:PStep;Var Form:String):String;
Var
 U,B,Q:String;
 P:PItem;
Begin
 U:=Subst(V,PS(S^.Url));
 If Pos('://',U)=0 Then Begin
  B:=Subst(V,BaseUrl);
  If B<>''Then Begin
   While(B<>'')and(B[Length(B)]='/')do Delete(B,Length(B),1);
   If(U='')or(U[1]<>'/')Then U:='/'+U;
   U:=B+U;
  End
   Else
  U:='http://'+U;
 End;
 Q:='';
 P:=S^.ParamList;
 While P<>NIL do Begin
  If Q<>''Then Q:=Q+'&';
  Q:=Q+UrlEncode(Subst(V,PS(P^.A)))+'='+UrlEncode(Subst(V,PS(P^.B)));
  P:=P^.Next;
 End;
 Form:='';
 If Q<>''Then Begin
  If IsBodyMethod(S^.Method)and(PS(S^.Body)='')and(PS(S^.BodyFile)='')Then Form:=Q
   Else
  Begin
   If Pos('?',U)>0 Then U:=U+'&'+Q
                   Else U:=U+'?'+Q;
  End;
 End;
 StepUrl:=U;
End;

Function ResolveLocation(V:PVU;Const Loc:String):String;
Var
 Base,Dir:String;
 P:Integer;
Begin
 If Pos('://',Loc)>0 Then ResolveLocation:=Loc Else Begin
  If V^.Tls Then Base:='https://'
            Else Base:='http://';
  If Copy(Loc,1,2)='//'Then Begin
   ResolveLocation:=Copy(Base,1,Length(Base)-2)+Loc;
   Exit;
  End;
  Base:=Base+V^.Host;
  If Not((V^.Tls and(V^.Port=443))or(Not V^.Tls and(V^.Port=80)))Then Base:=Base+':'+IStr(V^.Port);
  If(Loc<>'')and(Loc[1]='/')Then ResolveLocation:=Base+Loc
   Else
  Begin
   Dir:=V^.Path;
   P:=Pos('?',Dir);
   If P>0 Then Dir:=Copy(Dir,1,P-1);
   P:=Length(Dir);
   While(P>0)and(Dir[P]<>'/')do Dec(P);
   Dir:=Copy(Dir,1,P);
   If Dir=''Then Dir:='/';
   ResolveLocation:=Base+Dir+Loc;
  End;
 End;
End;

Procedure ReqAdd(V:PVU;Const S:String);
Begin
 If V^.ReqLen+Length(S)>V^.ReqCap Then Exit;
 Move(S[1],V^.ReqBuf^[V^.ReqLen],Length(S));
 Inc(V^.ReqLen,Length(S));
End;

Function ItemsHave(L:PItem;Const Name:String):Boolean;
Var
 U:String;
Begin
 ItemsHave:=False;
 U:=UpStr(Name)+':';
 While L<>NIL do Begin
  If StartsWith(UpStr(Trim(PS(L^.A))),U)and Not L^.Off Then Begin
   ItemsHave:=True;
   Exit;
  End;
  L:=L^.Next;
 End;
End;

Function CountItems(L:PItem):Integer;
Var
 N:Integer;
Begin
 N:=0;
 While L<>NIL do Begin
  Inc(N);
  L:=L^.Next;
 End;
 CountItems:=N;
End;

Procedure ReqAddHeaders(V:PVU;L:PItem);
Begin
 While L<>NIL do Begin
  If Not L^.Off Then Begin
   ReqAdd(V,Subst(V,PS(L^.A)));
   ReqAdd(V,#13#10);
  End;
  L:=L^.Next;
 End;
End;

Function HasUserHeader(S:PStep;G:PGroup;Const Name:String):Boolean;
Begin
 HasUserHeader:=ItemsHave(S^.Headers,Name)or ItemsHave(G^.Headers,Name)or
                ItemsHave(GlobalHeaders,Name);
End;

Procedure BuildRequest(V:PVU;S:PStep);
Var
 G:PGroup;
 Body,HostHdr,Target:String;
 BodyLen,Cap:LongInt;
 UseFile,KA:Boolean;
Begin
 G:=Groups[V^.Group];
 Body:='';
 UseFile:=False;
 If V^.SendBody Then Begin
  If S^.BodyData<>NIL Then UseFile:=True Else
  If PS(S^.Body)<>''Then Body:=Subst(V,PS(S^.Body))
                    Else Body:=V^.FormBody;
 End;
 If UseFile Then BodyLen:=S^.BodyLen
            Else BodyLen:=Length(Body);
 Cap:=2048+Length(V^.Path)+LongInt(260)*(CountItems(S^.Headers)+CountItems(G^.Headers)+
      CountItems(GlobalHeaders))+Length(PS(V^.Cookies))+BodyLen;
 If V^.ReqBuf<>NIL Then FreeMem(V^.ReqBuf,V^.ReqCap);
 GetMem(V^.ReqBuf,Cap);
 V^.ReqCap:=Cap;
 V^.ReqLen:=0;
 V^.ReqPos:=0;
 HostHdr:=V^.Host;
 If Not((V^.Tls and(V^.Port=443))or(Not V^.Tls and(V^.Port=80)))Then HostHdr:=HostHdr+':'+IStr(V^.Port);
 If(ProxyHost<>'')and Not V^.Tls Then Begin
  Target:='http://'+HostHdr+V^.Path;
 End
  Else
 Target:=V^.Path;
 ReqAdd(V,V^.Method+' '+Target+' HTTP/1.1'#13#10);
 ReqAdd(V,'Host: '+HostHdr+#13#10);
 KA:=UseKeepAlive and S^.KeepAlive;
 If KA Then ReqAdd(V,'Connection: keep-alive'#13#10)
       Else ReqAdd(V,'Connection: close'#13#10);
 V^.ReqHdrStart:=V^.ReqLen;
 If Not HasUserHeader(S,G,'User-Agent')Then ReqAdd(V,'User-Agent: '+UserAgent+#13#10);
 If Not HasUserHeader(S,G,'Accept')Then ReqAdd(V,'Accept: */*'#13#10);
 ReqAddHeaders(V,GlobalHeaders);
 ReqAddHeaders(V,G^.Headers);
 ReqAddHeaders(V,S^.Headers);
 If UseCookies and(PS(V^.Cookies)<>'')Then ReqAdd(V,'Cookie: '+PS(V^.Cookies)+#13#10);
 If(BodyLen>0)and Not HasUserHeader(S,G,'Content-Type')Then Begin
  If(Body=V^.FormBody)and(Body<>'')Then ReqAdd(V,'Content-Type: application/x-www-form-urlencoded'#13#10) Else
  If(Body<>'')and(Body[1]in['{','['])Then ReqAdd(V,'Content-Type: application/json'#13#10)
                                     Else ReqAdd(V,'Content-Type: text/plain; charset=UTF-8'#13#10);
 End;
 If(BodyLen>0)or IsBodyMethod(V^.Method)Then ReqAdd(V,'Content-Length: '+IStr(BodyLen)+#13#10);
 ReqAdd(V,#13#10);
 V^.ReqBodyStart:=V^.ReqLen;
 If UseFile Then Begin
  If V^.ReqLen+BodyLen<=V^.ReqCap Then Begin
   Move(S^.BodyData^,V^.ReqBuf^[V^.ReqLen],BodyLen);
   Inc(V^.ReqLen,BodyLen);
  End;
 End
  Else
 ReqAdd(V,Body);
End;

{ -------------------------------------------------------------------
  Analyse des reponses HTTP
  ------------------------------------------------------------------- }

Procedure ParseRespHeaders(V:PVU);
Var
 I,Start:LongInt;
 L,N,Val:String;
 First:Boolean;
 P:Integer;
Begin
 V^.Status:=0;
 V^.StatusMsg:='';
 V^.ContentLen:=-1;
 V^.Chunked:=False;
 V^.ConnClose:=False;
 V^.KeepAliveHdr:=False;
 V^.Http10:=False;
 V^.Location:='';
 First:=True;
 Start:=0;
 For I:=0 to V^.HdrLen-1 do If V^.HdrBuf^[I]=10 Then Begin
  L:=MemStr(V^.HdrBuf,Start,I-Start);
  If(L<>'')and(L[Length(L)]=#13)Then Delete(L,Length(L),1);
  Start:=I+1;
  If L=''Then Continue;
  If First Then Begin
   First:=False;
   V^.Http10:=Copy(L,1,8)='HTTP/1.0';
   P:=Pos(' ',L);
   If P>0 Then Begin
    V^.Status:=StrToLong(Copy(L,P+1,3),0);
    V^.StatusMsg:=Copy(L,P+5,60);
   End;
  End
   Else
  Begin
   P:=Pos(':',L);
   If P>0 Then Begin
    N:=UpStr(Trim(Copy(L,1,P-1)));
    Val:=Trim(Copy(L,P+1,255));
    If N='CONTENT-LENGTH'Then V^.ContentLen:=StrToLong(Val,-1) Else
    If N='TRANSFER-ENCODING'Then Begin
     If Pos('CHUNKED',UpStr(Val))>0 Then V^.Chunked:=True;
    End
     Else
    If(N='CONNECTION')or(N='PROXY-CONNECTION')Then Begin
     If UpStr(Val)='CLOSE'Then V^.ConnClose:=True;
     If UpStr(Val)='KEEP-ALIVE'Then V^.KeepAliveHdr:=True;
    End
     Else
    If N='LOCATION'Then V^.Location:=Val Else
    If(N='SET-COOKIE')and UseCookies Then CookieSet(V,Val);
   End;
  End;
 End;
 If V^.Http10 and Not V^.KeepAliveHdr Then V^.ConnClose:=True;
End;

 { Alimente l'analyseur de reponse. Retourne 1 si la reponse est
   complete, 0 s'il faut d'autres donnees, -1 en cas d'erreur. }
Function FeedResponse(V:PVU;Buf:PByteArr;Len:LongInt):Integer;
Var
 I,N,Size:LongInt;
 C:Byte;
 J,D:Integer;
 H:String;
Begin
 FeedResponse:=0;
 I:=0;
 While I<Len do Begin
  If Not V^.HdrDone Then Begin
   EnsureHdr(V);
   C:=Buf^[I];
   Inc(I);
   If V^.HdrLen>=HdrCap Then Begin
    V^.ErrMsg:='En-tetes de reponse trop volumineux';
    FeedResponse:=-1;
    Exit;
   End;
   V^.HdrBuf^[V^.HdrLen]:=C;
   Inc(V^.HdrLen);
   If(C=10)and(V^.HdrLen>=2)and((V^.HdrBuf^[V^.HdrLen-2]=10)or
     ((V^.HdrLen>=3)and(V^.HdrBuf^[V^.HdrLen-2]=13)and(V^.HdrBuf^[V^.HdrLen-3]=10)))Then Begin
    ParseRespHeaders(V);
    If(V^.Status>=100)and(V^.Status<200)and(V^.Status<>101)Then Begin
     V^.HdrLen:=0;
     Continue;
    End;
    V^.HdrDone:=True;
    If(V^.Method='HEAD')or(V^.Status=204)or(V^.Status=304)or(V^.Status<200)Then V^.BodyMode:=bmNone Else
    If V^.Chunked Then Begin
     V^.BodyMode:=bmChunked;
     V^.ChunkState:=csSize;
     V^.ChunkLine:='';
    End
     Else
    If V^.ContentLen>=0 Then Begin
     V^.BodyMode:=bmLength;
     V^.Remain:=V^.ContentLen;
    End
     Else
    Begin
     V^.BodyMode:=bmClose;
     V^.ConnClose:=True;
    End;
    If(V^.BodyMode=bmNone)or((V^.BodyMode=bmLength)and(V^.Remain=0))Then Begin
     FeedResponse:=1;
     Exit;
    End;
   End;
  End
   Else
  Case V^.BodyMode of
   bmLength:Begin
    N:=Len-I;
    If N>V^.Remain Then N:=V^.Remain;
    StoreBody(V,@Buf^[I],N);
    Inc(I,N);
    Dec(V^.Remain,N);
    If V^.Remain<=0 Then Begin
     FeedResponse:=1;
     Exit;
    End;
   End;
   bmClose:Begin
    StoreBody(V,@Buf^[I],Len-I);
    I:=Len;
   End;
   bmChunked:Case V^.ChunkState of
    csSize:Begin
     C:=Buf^[I];
     Inc(I);
     If C=10 Then Begin
      H:=V^.ChunkLine;
      J:=Pos(';',H);
      If J>0 Then H:=Copy(H,1,J-1);
      H:=Trim(H);
      If H=''Then Begin
       V^.ErrMsg:='Taille de morceau (chunk) invalide';
       FeedResponse:=-1;
       Exit;
      End;
      Size:=0;
      For J:=1 to Length(H)do Begin
       D:=HexVal(H[J]);
       If D<0 Then Begin
        V^.ErrMsg:='Taille de morceau (chunk) invalide';
        FeedResponse:=-1;
        Exit;
       End;
       Size:=Size*16+D;
      End;
      V^.ChunkLine:='';
      If Size=0 Then Begin
       V^.ChunkState:=csTrailer;
       V^.Remain:=0;
      End
       Else
      Begin
       V^.Remain:=Size;
       V^.ChunkState:=csData;
      End;
     End
      Else
     If(C<>13)and(Length(V^.ChunkLine)<20)Then V^.ChunkLine:=V^.ChunkLine+Chr(C);
    End;
    csData:Begin
     N:=Len-I;
     If N>V^.Remain Then N:=V^.Remain;
     StoreBody(V,@Buf^[I],N);
     Inc(I,N);
     Dec(V^.Remain,N);
     If V^.Remain<=0 Then V^.ChunkState:=csDataEnd;
    End;
    csDataEnd:Begin
     C:=Buf^[I];
     Inc(I);
     If C=10 Then V^.ChunkState:=csSize;
    End;
    csTrailer:Begin
     C:=Buf^[I];
     Inc(I);
     If C=10 Then Begin
      If V^.Remain=0 Then Begin
       FeedResponse:=1;
       Exit;
      End;
      V^.Remain:=0;
     End
      Else
     If C<>13 Then Inc(V^.Remain);
    End;
   End;
   Else I:=Len;
  End;
 End;
End;

{ -------------------------------------------------------------------
  Fin d'un echantillon
  ------------------------------------------------------------------- }

Procedure VUFinish(V:PVU);Forward;

{$IFDEF PMGUI}
Procedure GuiCaptureSample(V:PVU;S:PStep;Ok:Boolean;Code:Word;Const CodeStr,Msg,Fail,Target:String;
                           El,Lat,Con:LongInt);Forward;
Procedure GuiPump;Forward;
{$ENDIF}

Procedure CloseTransaction(V:PVU);
Var
 El:LongInt;
 Code:String;
Begin
 If Not V^.TxActive Then Exit;
 V^.TxActive:=False;
 El:=Round(NowMs-V^.TxStart);
 If V^.TxOk Then Code:='200'
            Else Code:='500';
 RecordSample(V,V^.TxLabel,Round(V^.TxStart),El,El,0,V^.TxBytes,V^.TxSent,StrToLong(Code,0),Code,
              'Number of samples in transaction : '+IStr(V^.TxCount)+
              ', number of failing samples : '+IStr(V^.TxFail),
              V^.TxOk,V^.TxMsg,'');
End;

Procedure CompleteSample(V:PVU;TOk:Boolean;Code:Word;Const CodeStr,Msg,Fail:String);
Var
 S:PStep;
 G:PGroup;
 Ok,HasCode:Boolean;
 F,Target:String;
 El,Lat,Con:LongInt;
Begin
 S:=Steps[V^.StepIdx];
 G:=Groups[V^.Group];
 If V^.UseWorker Then Begin
  El:=Round(V^.WinAccum);
  Lat:=Round(V^.WinLat);
 End
  Else
 Begin
  El:=Round(NowMs-V^.T0);
  If V^.TFirst>0 Then Lat:=Round(V^.TFirst-V^.T0) Else
  If S^.Kind in[skHttp,skTcp]Then Lat:=El
                             Else Lat:=0;
 End;
 If Lat>El Then Lat:=El;
 Con:=Round(V^.ConnMs);
 If Con>El Then Con:=El;
 F:=Fail;
 Ok:=TOk;
 If TOk Then Begin
  HasCode:=False;
  If Not CheckAsserts(V,G^.Asserts,Code,El,V^.RecvBytes,F,HasCode)Then Ok:=False;
  If Not CheckAsserts(V,S^.Asserts,Code,El,V^.RecvBytes,F,HasCode)Then Ok:=False;
  If(S^.Kind=skHttp)and Not HasCode and(Code>=400)Then Begin
   Ok:=False;
   If F=''Then F:='Code de reponse HTTP '+IStr(Code)+' '+V^.StatusMsg;
  End;
  RunExtractors(V,S^.Extracts);
 End
  Else
 If F=''Then F:=Msg;
 If S^.Kind=skHttp Then Target:=V^.Url
                   Else Target:=Subst(V,PS(S^.Url));
 RecordSample(V,V^.LabelIdx,Round(V^.T0),El,Lat,Con,V^.RecvBytes,V^.SentBytes,
              Code,CodeStr,Msg,Ok,F,Target);
 V^.LastOk:=Ok;
 {$IFDEF PMGUI}
  If GuiCapture Then GuiCaptureSample(V,S,Ok,Code,CodeStr,Msg,F,Target,El,Lat,Con);
 {$ENDIF}
 If V^.TxActive Then Begin
  Inc(V^.TxCount);
  Inc(V^.TxBytes,V^.RecvBytes);
  Inc(V^.TxSent,V^.SentBytes);
  If Not Ok Then Begin
   V^.TxOk:=False;
   Inc(V^.TxFail);
   If V^.TxMsg=''Then V^.TxMsg:=Copy(F,1,100);
  End;
 End;
 FreeBuffers(V);
 V^.UseWorker:=False;
 Inc(V^.StepIdx);
 V^.State:=vsReady;
 V^.TimerDone:=False;
 If Not Ok Then Case G^.OnError of
  oeStopThread:V^.StopNow:=True;
  oeStopTest:Begin
   If Not StopRequested Then WriteLn('Erreur sur "',Labels[V^.LabelIdx].Name,'" : arret du test demande.');
   StopRequested:=True;
  End;
  oeNextLoop:Begin
   CloseTransaction(V);
   V^.StepIdx:=G^.LastStep+1;
  End;
 End;
 If(S^.Think>0)and(V^.State=vsReady)and Not V^.StopNow and Not IgnoreTimers Then Begin
  V^.State:=vsTimer;
  V^.WakeAt:=NowMs+S^.Think;
 End;
End;

 { Echec de transport (connexion, delai, protocole) }
Procedure SampleFail(V:PVU;Const Cls,Msg:String);
Begin
 CloseConn(V);
 CompleteSample(V,False,0,'Non HTTP response code: '+Cls,'Non HTTP response message: '+Msg,Msg);
End;

{ -------------------------------------------------------------------
  Echantillonneurs synchrones : fichier, programme, DNS
  ------------------------------------------------------------------- }

Procedure RunFile(V:PVU;S:PStep);
Var
 F:File;
 Mode,Path:String;
 R:Integer;
 N:LongInt;
 Got:{$IFDEF FPC}LongInt{$ELSE}Word{$ENDIF};
Begin
 Path:=Subst(V,PS(S^.Url));
 Mode:=UpStr(PS(S^.Expect));
 If RecvTmp=NIL Then GetMem(RecvTmp,RecvTmpSize);
 Assign(F,Path);
 If Mode='WRITE'Then Begin
  {$I-}Rewrite(F,1);{$I+}
  R:=IOResult;
  If R=0 Then Begin
   FillChar(RecvTmp^,RecvTmpSize,Ord('P'));
   N:=S^.Size;
   If N<=0 Then N:=1024;
   While(N>0)and(R=0)do Begin
    {$I-}BlockWrite(F,RecvTmp^,MinL(N,RecvTmpSize));{$I+}
    R:=IOResult;
    Inc(V^.SentBytes,MinL(N,RecvTmpSize));
    Dec(N,MinL(N,RecvTmpSize));
   End;
   {$I-}Close(F);{$I+}
   If IOResult<>0 Then;
  End;
 End
  Else
 Begin
  {$I-}Reset(F,1);{$I+}
  R:=IOResult;
  If(R=0)and(Mode='READ')Then Begin
   Repeat
    {$I-}BlockRead(F,RecvTmp^,RecvTmpSize,Got);{$I+}
    If IOResult<>0 Then Got:=0;
    Inc(V^.RecvBytes,Got);
    StoreBody(V,RecvTmp,Got);
   Until Got=0;
  End;
  If R=0 Then Begin
   {$I-}Close(F);{$I+}
   If IOResult<>0 Then;
  End;
 End;
 If R=0 Then CompleteSample(V,True,200,'200','OK','')
        Else CompleteSample(V,False,R,IStr(R),'Erreur d''entree/sortie '+IStr(R)+' sur '+Path,
                            'Erreur d''entree/sortie '+IStr(R)+' sur '+Path);
End;

Procedure RunExec(V:PVU;S:PStep);
Var
 Prog,Params:String;
 E,X:Integer;
Begin
 Prog:=Subst(V,PS(S^.Url));
 Params:=Subst(V,PS(S^.Params));
 SwapVectors;
 Exec(Prog,Params);
 SwapVectors;
 E:=DosError;
 X:=DosExitCode;
 If E<>0 Then
  CompleteSample(V,False,E,IStr(E),'Erreur DOS '+IStr(E)+' a l''execution de '+Prog,
                 'Erreur DOS '+IStr(E)+' a l''execution de '+Prog)
  Else
 If(S^.ExitCode>=0)and(X<>S^.ExitCode)Then
  CompleteSample(V,False,X,IStr(X),'Code de sortie '+IStr(X),
                 'Code de sortie '+IStr(X)+' au lieu de '+IStr(S^.ExitCode))
  Else
 CompleteSample(V,True,X,IStr(X),'Code de sortie '+IStr(X),'');
End;

Procedure RunDns(V:PVU;S:PStep);
{$IFDEF PMNET}
Var
 Host,Ip:String;
 Addr:LongWord;
 B:Array[0..3] of Byte absolute Addr;
{$ENDIF}
Begin
 {$IFDEF PMNET}
  NetInit;
  Host:=Subst(V,PS(S^.Url));
  If NetResolve(Host,Addr,False)Then Begin
   Ip:=IStr(B[0])+'.'+IStr(B[1])+'.'+IStr(B[2])+'.'+IStr(B[3]);
   If S^.NeedBody Then Begin
    EnsureBody(V);
    Move(Ip[1],V^.BodyBuf^[0],Length(Ip));
    V^.BodyLen:=Length(Ip);
   End;
   V^.RecvBytes:=Length(Ip);
   CompleteSample(V,True,200,'200',Ip,'');
  End
   Else
  CompleteSample(V,False,0,'Non HTTP response code: UnknownHostException',
                 'Non HTTP response message: '+Host,'Hote inconnu : '+Host);
 {$ELSE}
  CompleteSample(V,False,0,'Non HTTP response code: UnsupportedOperationException',
                 'Non HTTP response message: reseau non disponible sous DOS',
                 'Reseau non disponible sous DOS');
 {$ENDIF}
End;

{ -------------------------------------------------------------------
  Echantillonneurs reseau (HTTP, TCP) : machine a etats non bloquante
  ------------------------------------------------------------------- }

{$IFDEF PMNET}

Function ConnKey(V:PVU):String;
Begin
 If ProxyHost<>''Then Begin
  If V^.Tls Then ConnKey:='T:'+V^.Host+':'+IStr(V^.Port)
            Else ConnKey:='P:'+ProxyHost+':'+IStr(ProxyPort);
 End
  Else
 Begin
  If V^.Tls Then ConnKey:='S:'+V^.Host+':'+IStr(V^.Port)
            Else ConnKey:='H:'+V^.Host+':'+IStr(V^.Port);
 End;
End;

Function StepTimeout(S:PStep):LongInt;
Begin
 If S^.Timeout>0 Then StepTimeout:=S^.Timeout
                 Else StepTimeout:=DefTimeout;
End;

Function StepConnTimeout(S:PStep):LongInt;
Begin
 If S^.ConnTimeout>0 Then StepConnTimeout:=S^.ConnTimeout
                     Else StepConnTimeout:=DefConnTimeout;
End;

Procedure NetFail(V:PVU;E:LongInt);
Var
 Cls,Msg:String;
Begin
 NetErrDesc(E,Cls,Msg);
 SampleFail(V,Cls,Msg);
End;

Procedure HttpDone(V:PVU);Forward;
Procedure HttpConnect(V:PVU);Forward;

 { Nouvelle tentative sur une connexion persistante fermee par le serveur }
Function TryRetry(V:PVU):Boolean;
Begin
 TryRetry:=False;
 If V^.Reused and Not V^.Retried and(V^.RecvBytes=0)Then Begin
  CloseConn(V);
  V^.Retried:=True;
  V^.Reused:=False;
  V^.ReqPos:=0;
  V^.SentBytes:=0;
  V^.HdrLen:=0;
  V^.HdrDone:=False;
  HttpConnect(V);
  TryRetry:=True;
 End;
End;

Procedure StartRecv(V:PVU);
Begin
 V^.State:=vsRecv;
 V^.PollEv:=1;
 V^.HdrLen:=0;
 V^.HdrDone:=False;
 V^.BodyLen:=0;
 V^.BodyMode:=bmClose;
 V^.Deadline:=NowMs+StepTimeout(Steps[V^.StepIdx]);
End;

Procedure DoSend(V:PVU);
Var
 N:LongInt;
 {$IFDEF UNIX}
 E:LongInt;
 {$ENDIF}
Begin
 While V^.ReqPos<V^.ReqLen do Begin
  {$IFDEF UNIX}
  If V^.Ssl<>NIL Then Begin
   N:=SslWriteFn(V^.Ssl,@V^.ReqBuf^[V^.ReqPos],V^.ReqLen-V^.ReqPos);
   If N<=0 Then Begin
    E:=SslGetErrorFn(V^.Ssl,N);
    If E=2 Then Begin
     V^.PollEv:=1;
     Exit;
    End;
    If E=3 Then Begin
     V^.PollEv:=2;
     Exit;
    End;
    If Not TryRetry(V)Then SampleFail(V,'SSLException','Erreur d''ecriture TLS');
    Exit;
   End;
  End
   Else
  {$ENDIF}
  Begin
   N:=NetSend(V^.Sock,@V^.ReqBuf^[V^.ReqPos],V^.ReqLen-V^.ReqPos);
   If N=-1 Then Begin
    V^.PollEv:=2;
    Exit;
   End;
   If N<0 Then Begin
    If Not TryRetry(V)Then NetFail(V,NetLastErr);
    Exit;
   End;
  End;
  Inc(V^.ReqPos,N);
  Inc(V^.SentBytes,N);
 End;
 If V^.IsTcp and Not Steps[V^.StepIdx]^.ReadResp Then Begin
  CloseConn(V);
  CompleteSample(V,True,200,'200','Donnees envoyees','');
  Exit;
 End;
 StartRecv(V);
End;

 { Fin d'un echantillon TCP }
Procedure TcpDone(V:PVU;Closed,TimedOut:Boolean);
Var
 Expect:String;
Begin
 CloseConn(V);
 Expect:=Unescape(Subst(V,PS(Steps[V^.StepIdx]^.Expect)));
 If(Expect<>'')and(MemPos(V^.BodyBuf,V^.BodyLen,Expect)<0)Then Begin
  If TimedOut Then CompleteSample(V,False,0,'Non HTTP response code: SocketTimeoutException',
                                  'Non HTTP response message: Read timed out',
                                  'Delai depasse en attente de : '+Expect)
              Else CompleteSample(V,False,0,'Non HTTP response code: SocketException',
                                  'Non HTTP response message: connexion fermee',
                                  'Connexion fermee avant de recevoir : '+Expect);
 End
  Else
 If TimedOut and(V^.RecvBytes=0)Then
  CompleteSample(V,False,0,'Non HTTP response code: SocketTimeoutException',
                 'Non HTTP response message: Read timed out','Aucune donnee recue')
  Else
 CompleteSample(V,True,200,'200','OK','');
End;

Procedure DoRecv(V:PVU);
Var
 N:LongInt;
 R,Loops:Integer;
 Expect:String;
 {$IFDEF UNIX}
 E:LongInt;
 {$ENDIF}
Begin
 Loops:=0;
 While Loops<64 do Begin
  Inc(Loops);
  {$IFDEF UNIX}
  If V^.Ssl<>NIL Then Begin
   N:=SslReadFn(V^.Ssl,RecvTmp,RecvTmpSize);
   If N<=0 Then Begin
    E:=SslGetErrorFn(V^.Ssl,N);
    If E=2 Then N:=-1 Else
    If E=3 Then Begin
     V^.PollEv:=2;
     Exit;
    End
     Else
    If(E=6)or((E=5)and(N=0))Then N:=0
                            Else N:=-2;
   End;
  End
   Else
  {$ENDIF}
  N:=NetRecv(V^.Sock,RecvTmp,RecvTmpSize);
  If N>0 Then Begin
   If V^.TFirst=0 Then V^.TFirst:=NowMs;
   Inc(V^.RecvBytes,N);
   If V^.IsTcp Then Begin
    StoreBody(V,RecvTmp,N);
    Expect:=Unescape(Subst(V,PS(Steps[V^.StepIdx]^.Expect)));
    If(Expect<>'')and(MemPos(V^.BodyBuf,V^.BodyLen,Expect)>=0)Then Begin
     TcpDone(V,False,False);
     Exit;
    End;
   End
    Else
   Begin
    R:=FeedResponse(V,RecvTmp,N);
    If R=1 Then Begin
     HttpDone(V);
     Exit;
    End;
    If R<0 Then Begin
     SampleFail(V,'ProtocolException',V^.ErrMsg);
     Exit;
    End;
   End;
  End
   Else
  If N=0 Then Begin
   If V^.IsTcp Then TcpDone(V,True,False) Else
   If V^.HdrDone and(V^.BodyMode=bmClose)Then Begin
    V^.ConnClose:=True;
    HttpDone(V);
   End
    Else
   If Not TryRetry(V)Then Begin
    If V^.RecvBytes=0 Then SampleFail(V,'NoHttpResponseException','Le serveur n''a pas repondu')
                      Else SampleFail(V,'ConnectionClosedException','Connexion fermee avant la fin de la reponse');
   End;
   Exit;
  End
   Else
  If N=-1 Then Begin
   V^.PollEv:=1;
   Exit;
  End
   Else
  Begin
   {$IFDEF UNIX}
   If V^.Ssl<>NIL Then Begin
    If Not TryRetry(V)Then SampleFail(V,'SSLException','Erreur de lecture TLS');
    Exit;
   End;
   {$ENDIF}
   If Not TryRetry(V)Then NetFail(V,NetLastErr);
   Exit;
  End;
 End;
End;

{$IFDEF UNIX}
Procedure DoHandshake(V:PVU);
Var
 R,E:LongInt;
Begin
 R:=SslConnectFn(V^.Ssl);
 If R=1 Then Begin
  V^.State:=vsSend;
  V^.PollEv:=2;
  DoSend(V);
  Exit;
 End;
 E:=SslGetErrorFn(V^.Ssl,R);
 If E=2 Then V^.PollEv:=1 Else
 If E=3 Then V^.PollEv:=2
        Else SampleFail(V,'SSLHandshakeException','Echec de la negociation TLS');
End;

Procedure TlsBegin(V:PVU);
Var
 Z:Array[0..127] of Char;
 I:Integer;
Begin
 V^.Ssl:=SslNewFn(SslCtx);
 If V^.Ssl=NIL Then Begin
  SampleFail(V,'SSLException','Creation de la session TLS impossible');
  Exit;
 End;
 SslSetFdFn(V^.Ssl,V^.Sock);
 For I:=1 to Length(V^.Host)do Z[I-1]:=V^.Host[I];
 Z[Length(V^.Host)]:=#0;
 If Pointer(SslCtrlFn)<>NIL Then SslCtrlFn(V^.Ssl,55,0,@Z);
 V^.State:=vsTls;
 V^.PollEv:=2;
 DoHandshake(V);
End;
{$ENDIF}

 { Tunnel CONNECT au travers du mandataire (HTTPS sous Unix) }
Procedure DoProxy(V:PVU);
Var
 N:LongInt;
 L:String;
 P:LongInt;
Begin
 If V^.ProxyPhase=0 Then Begin
  While V^.ProxyPos<Length(V^.ProxyReq)do Begin
   N:=NetSend(V^.Sock,@V^.ProxyReq[V^.ProxyPos+1],Length(V^.ProxyReq)-V^.ProxyPos);
   If N=-1 Then Begin
    V^.PollEv:=2;
    Exit;
   End;
   If N<0 Then Begin
    NetFail(V,NetLastErr);
    Exit;
   End;
   Inc(V^.ProxyPos,N);
  End;
  V^.ProxyPhase:=1;
  V^.PollEv:=1;
  V^.HdrLen:=0;
 End;
 Repeat
  N:=NetRecv(V^.Sock,RecvTmp,1);
  If N=-1 Then Begin
   V^.PollEv:=1;
   Exit;
  End;
  If N<=0 Then Begin
   SampleFail(V,'ConnectException','Le mandataire a ferme la connexion');
   Exit;
  End;
  EnsureHdr(V);
  If V^.HdrLen<HdrCap Then Begin
   V^.HdrBuf^[V^.HdrLen]:=RecvTmp^[0];
   Inc(V^.HdrLen);
  End;
  P:=MemPos(V^.HdrBuf,V^.HdrLen,#13#10#13#10);
 Until P>=0;
 L:=MemStr(V^.HdrBuf,0,V^.HdrLen);
 V^.HdrLen:=0;
 If Pos(' 200',L)=0 Then Begin
  SampleFail(V,'ConnectException','Le mandataire a refuse le tunnel : '+Copy(L,1,40));
  Exit;
 End;
 {$IFDEF UNIX}
  TlsBegin(V);
 {$ENDIF}
End;

Procedure OnConnected(V:PVU);
Begin
 V^.ConnMs:=V^.ConnMs+(NowMs-V^.TConnStart);
 V^.Connected:=True;
 V^.Deadline:=NowMs+StepTimeout(Steps[V^.StepIdx]);
 If V^.Tls and Not V^.IsTcp Then Begin
  If ProxyHost<>''Then Begin
   V^.ProxyReq:='CONNECT '+V^.Host+':'+IStr(V^.Port)+' HTTP/1.1'#13#10'Host: '+
                V^.Host+':'+IStr(V^.Port)+#13#10#13#10;
   V^.ProxyPos:=0;
   V^.ProxyPhase:=0;
   V^.State:=vsProxy;
   V^.PollEv:=2;
   DoProxy(V);
  End
   Else
  Begin
   {$IFDEF UNIX}
    TlsBegin(V);
   {$ENDIF}
  End;
 End
  Else
 Begin
  V^.State:=vsSend;
  V^.PollEv:=2;
  DoSend(V);
 End;
End;

Procedure HttpConnect(V:PVU);
Var
 H:String;
 P:Word;
 Addr:LongWord;
 R:Integer;
Begin
 If(ProxyHost<>'')and Not V^.IsTcp Then Begin
  H:=ProxyHost;
  P:=ProxyPort;
 End
  Else
 Begin
  H:=V^.Host;
  P:=V^.Port;
 End;
 If Not NetResolve(H,Addr,True)Then Begin
  SampleFail(V,'UnknownHostException','Hote inconnu : '+H);
  Exit;
 End;
 V^.TConnStart:=NowMs;
 R:=NetOpen(Addr,P,V^.Sock);
 If R<0 Then Begin
  NetFail(V,NetLastErr);
  Exit;
 End;
 V^.ConnHost:=ConnKey(V);
 V^.Connected:=False;
 V^.State:=vsConnect;
 V^.PollEv:=2;
 V^.Deadline:=NowMs+StepConnTimeout(Steps[V^.StepIdx]);
 If R=1 Then OnConnected(V);
End;

{$IFDEF WINDOWS}
Procedure WinHttpsStart(V:PVU);
Var
 R:PWinReq;
 S:PStep;
 I,N:LongInt;
 Tid:LongWord;
Begin
 S:=Steps[V^.StepIdx];
 If Not WinInetSession Then Begin
  SampleFail(V,'SSLException','WinInet indisponible');
  Exit;
 End;
 If V^.WReq=NIL Then GetMem(V^.WReq,SizeOf(TWinReq));
 R:=PWinReq(V^.WReq);
 For I:=1 to Length(V^.Host)do R^.Host[I-1]:=V^.Host[I];
 R^.Host[Length(V^.Host)]:=#0;
 For I:=1 to Length(V^.Path)do R^.Obj[I-1]:=V^.Path[I];
 R^.Obj[Length(V^.Path)]:=#0;
 For I:=1 to Length(V^.Method)do R^.Verb[I-1]:=V^.Method[I];
 R^.Verb[Length(V^.Method)]:=#0;
 N:=V^.ReqBodyStart-2-V^.ReqHdrStart;
 If N<0 Then N:=0;
 If N>SizeOf(R^.Headers)-1 Then N:=SizeOf(R^.Headers)-1;
 If N>0 Then Move(V^.ReqBuf^[V^.ReqHdrStart],R^.Headers,N);
 R^.Headers[N]:=#0;
 R^.HeadersLen:=N;
 If V^.ReqLen>V^.ReqBodyStart Then Begin
  R^.Body:=@V^.ReqBuf^[V^.ReqBodyStart];
  R^.BodyLen:=V^.ReqLen-V^.ReqBodyStart;
 End
  Else
 Begin
  R^.Body:=NIL;
  R^.BodyLen:=0;
 End;
 R^.Port:=V^.Port;
 R^.Secure:=True;
 R^.Timeout:=StepTimeout(S);
 If S^.NeedBody Then Begin
  EnsureBody(V);
  R^.Resp:=V^.BodyBuf;
  R^.RespCap:=BodyCap;
 End
  Else
 Begin
  R^.Resp:=NIL;
  R^.RespCap:=0;
 End;
 R^.Done:=0;
 V^.UseWorker:=True;
 R^.Thread:=WinCreateThread(NIL,0,@WinHttpsWorker,R,0,Tid);
 If R^.Thread=0 Then Begin
  V^.UseWorker:=False;
  SampleFail(V,'SocketException','Creation du fil d''execution impossible');
  Exit;
 End;
 V^.State:=vsWorker;
End;

Procedure WinHttpsCheck(V:PVU);
Var
 R:PWinReq;
 Dur,Lat:Real;
 Cls,Msg:String;
Begin
 R:=PWinReq(V^.WReq);
 If R^.Done=0 Then Exit;
 WinWaitForSingleObject(R^.Thread,$FFFFFFFF);
 WinCloseHandle(R^.Thread);
 R^.Thread:=0;
 If QpcFreq=0 Then WinQueryPerformanceFrequency(QpcFreq);
 Dur:=(R^.TEnd-R^.TStart)*1000.0/QpcFreq;
 Lat:=(R^.TSent-R^.TStart)*1000.0/QpcFreq;
 If V^.WinLat<0 Then V^.WinLat:=V^.WinAccum+Lat;
 V^.WinAccum:=V^.WinAccum+Dur;
 Inc(V^.SentBytes,V^.ReqLen);
 If Not R^.Ok Then Begin
  NetErrDesc(R^.Err,Cls,Msg);
  SampleFail(V,Cls,Msg);
  Exit;
 End;
 EnsureHdr(V);
 V^.HdrLen:=MinL(R^.RawHdrLen,HdrCap);
 If V^.HdrLen>0 Then Move(R^.RawHdr,V^.HdrBuf^,V^.HdrLen);
 ParseRespHeaders(V);
 V^.Status:=R^.Status;
 V^.BodyLen:=R^.RespLen;
 Inc(V^.RecvBytes,R^.RawHdrLen+R^.RespTotal);
 V^.ConnClose:=False;
 HttpDone(V);
End;
{$ENDIF}

 { Demarre (ou poursuit apres une redirection) une requete HTTP }
Procedure HttpGo(V:PVU;Const U:String);
Var
 S:PStep;
Begin
 S:=Steps[V^.StepIdx];
 If Not ParseUrl(U,V^.Tls,V^.Host,V^.Port,V^.Path)Then Begin
  V^.Url:=U;
  SampleFail(V,'MalformedURLException','URL invalide : '+U);
  Exit;
 End;
 V^.Url:=U;
 If Not NetInit Then Begin
  SampleFail(V,'SocketException','Initialisation du reseau impossible');
  Exit;
 End;
 If RecvTmp=NIL Then GetMem(RecvTmp,RecvTmpSize);
 BuildRequest(V,S);
 If V^.Tls Then Begin
  {$IFDEF WINDOWS}
   If V^.Connected Then CloseConn(V);
   WinHttpsStart(V);
   Exit;
  {$ENDIF}
  {$IFDEF UNIX}
   If Not TlsLoad Then Begin
    SampleFail(V,'SSLException','Bibliotheque OpenSSL (libssl) introuvable pour HTTPS');
    Exit;
   End;
  {$ENDIF}
 End;
 V^.HdrLen:=0;
 V^.HdrDone:=False;
 If V^.Connected and(V^.ConnHost=ConnKey(V))and UseKeepAlive and S^.KeepAlive Then Begin
  V^.Reused:=True;
  V^.Deadline:=NowMs+StepTimeout(S);
  V^.State:=vsSend;
  V^.PollEv:=2;
  DoSend(V);
 End
  Else
 Begin
  If V^.Connected or(V^.Sock<>-1)Then CloseConn(V);
  V^.Reused:=False;
  HttpConnect(V);
 End;
End;

Procedure HttpDone(V:PVU);
Var
 S:PStep;
Begin
 S:=Steps[V^.StepIdx];
 If V^.ConnClose or Not UseKeepAlive or Not S^.KeepAlive Then CloseConn(V);
 If S^.Follow and((V^.Status=301)or(V^.Status=302)or(V^.Status=303)or(V^.Status=307)or(V^.Status=308))and(V^.Location<>'')and(V^.Redirects<10)Then Begin
  Inc(V^.Redirects);
  If(V^.Status=303)or(((V^.Status=301)or(V^.Status=302))and(V^.Method<>'GET')and(V^.Method<>'HEAD'))Then Begin
   V^.Method:='GET';
   V^.SendBody:=False;
  End;
  V^.Retried:=False;
  HttpGo(V,ResolveLocation(V,V^.Location));
  Exit;
 End;
 CompleteSample(V,True,V^.Status,IStr(V^.Status),V^.StatusMsg,'');
End;

Procedure StartHttp(V:PVU;S:PStep);
Var
 U,Form:String;
Begin
 U:=StepUrl(V,S,Form);
 V^.FormBody:=Form;
 V^.Method:=S^.Method;
 V^.SendBody:=True;
 V^.Redirects:=0;
 V^.Retried:=False;
 HttpGo(V,U);
End;

Procedure StartTcp(V:PVU;S:PStep);
Var
 Data:String;
 HP:String;
Begin
 V^.IsTcp:=True;
 V^.Tls:=False;
 HP:=Subst(V,PS(S^.Url));
 ParseHostPort(HP,V^.Host,V^.Port,23);
 V^.Url:='tcp://'+V^.Host+':'+IStr(V^.Port);
 If Not NetInit Then Begin
  SampleFail(V,'SocketException','Initialisation du reseau impossible');
  Exit;
 End;
 If RecvTmp=NIL Then GetMem(RecvTmp,RecvTmpSize);
 Data:=Unescape(Subst(V,PS(S^.Params)));
 If V^.ReqBuf<>NIL Then FreeMem(V^.ReqBuf,V^.ReqCap);
 V^.ReqCap:=Length(Data)+16;
 GetMem(V^.ReqBuf,V^.ReqCap);
 V^.ReqLen:=0;
 V^.ReqPos:=0;
 ReqAdd(V,Data);
 CloseConn(V);
 HttpConnect(V);
End;

 { Traitement d'un evenement reseau pour une unite virtuelle }
Procedure VUOnIO(V:PVU;Ev:Byte);
Var
 E:LongInt;
Begin
 Case V^.State of
  vsConnect:If(Ev and 6)<>0 Then Begin
   E:=NetSockError(V^.Sock);
   If E<>0 Then NetFail(V,E)
           Else OnConnected(V);
  End;
  vsProxy:DoProxy(V);
  {$IFDEF UNIX}
  vsTls:DoHandshake(V);
  {$ENDIF}
  vsSend:DoSend(V);
  vsRecv:DoRecv(V);
 End;
End;

 { Depassement de delai }
Procedure VUTimeout(V:PVU);
Begin
 If V^.IsTcp and(V^.State=vsRecv)Then Begin
  TcpDone(V,False,True);
  Exit;
 End;
 If V^.State=vsConnect Then SampleFail(V,'ConnectTimeoutException','Delai de connexion depasse')
                       Else SampleFail(V,'SocketTimeoutException','Delai de reponse depasse (Read timed out)');
End;
{$ENDIF}

{ -------------------------------------------------------------------
  Lecture des donnees CSV (CSV Data Set Config)
  ------------------------------------------------------------------- }

 { Retourne False si l'unite doit s'arreter (fin de fichier) }
Function ReadCsvFor(V:PVU):Boolean;
Var
 C:PCsv;
 Line,Name,Value:String;
 I,N:Integer;
 Eof_:Boolean;
Begin
 ReadCsvFor:=True;
 C:=CsvList;
 While C<>NIL do Begin
  If((C^.Group=0)or(C^.Group=V^.Group))and Not C^.Disabled Then Begin
   If Not C^.IsOpen and Not C^.AtEnd Then Begin
    Assign(C^.F,C^.FileName);
    {$I-}Reset(C^.F);{$I+}
    If IOResult<>0 Then Begin
     WriteLn('Avertissement : fichier CSV introuvable ',C^.FileName);
     C^.AtEnd:=True;
    End
     Else
    Begin
     C^.IsOpen:=True;
     If(Trim(C^.Names)='')and Not EOF(C^.F)Then ReadLn(C^.F,C^.Names);
    End;
   End;
   If C^.IsOpen Then Begin
    Eof_:=EOF(C^.F);
    If Eof_ and C^.Recycle Then Begin
     Close(C^.F);
     Reset(C^.F);
     Eof_:=EOF(C^.F);
    End;
    If Eof_ Then Begin
     If C^.StopThread Then Begin
      ReadCsvFor:=False;
      Exit;
     End;
     Line:='';
     N:=FieldCount(C^.Names,',');
     For I:=1 to N do SetVUVar(V,Trim(FieldOf(C^.Names,',',I)),'<EOF>');
    End
     Else
    Begin
     ReadLn(C^.F,Line);
     N:=FieldCount(C^.Names,',');
     For I:=1 to N do Begin
      Name:=Trim(FieldOf(C^.Names,',',I));
      Value:=FieldOf(Line,C^.Delim,I);
      If(Length(Value)>=2)and(Value[1]='"')and(Value[Length(Value)]='"')Then
       Value:=Copy(Value,2,Length(Value)-2);
      If Name<>''Then SetVUVar(V,Name,Value);
     End;
    End;
   End;
  End;
  C:=C^.Next;
 End;
End;

{ -------------------------------------------------------------------
  Minuteries
  ------------------------------------------------------------------- }

Function TimerValue(K:Byte;D,R:LongInt):Real;
Var
 U1,U2,Z:Real;
Begin
 Case K of
  tkConstant:TimerValue:=D;
  tkUniform:TimerValue:=D+Random*R;
  tkGaussian:Begin
   U1:=Random;
   If U1<1E-9 Then U1:=1E-9;
   U2:=Random;
   Z:=Sqrt(-2.0*Ln(U1))*Cos(2.0*Pi*U2);
   TimerValue:=MaxR(0,D+Z*R);
  End;
  Else TimerValue:=0;
 End;
End;

Function ComputeDelay(V:PVU;S:PStep):Real;
Var
 G:PGroup;
 D,N,Start,Interval:Real;
Begin
 G:=Groups[V^.Group];
 If IgnoreTimers Then Begin
  ComputeDelay:=0;
  Exit;
 End;
 D:=TimerValue(G^.TimerKind,G^.TimerDelay,G^.TimerRange)+
    TimerValue(S^.TimerKind,S^.TimerDelay,S^.TimerRange);
 If G^.Throughput>0 Then Begin
  Interval:=60000.0/G^.Throughput;
  N:=NowMs;
  Start:=MaxR(N+D,G^.NextPace);
  D:=Start-N;
  G^.NextPace:=Start+Interval;
 End;
 ComputeDelay:=D;
End;

{ -------------------------------------------------------------------
  Cycle de vie des unites virtuelles
  ------------------------------------------------------------------- }

Procedure VUFinish(V:PVU);
Var
 G:PGroup;
Begin
 If V^.State=vsDone Then Exit;
 G:=Groups[V^.Group];
 CloseTransaction(V);
 CloseConn(V);
 FreeBuffers(V);
 If V^.WasStarted Then Begin
  Dec(ActiveVU);
  Inc(FinishedVU);
 End;
 Inc(G^.Finished);
 V^.State:=vsDone;
End;

Procedure VUStartRun(V:PVU);
Var
 G:PGroup;
Begin
 G:=Groups[V^.Group];
 V^.WasStarted:=True;
 Inc(ActiveVU);
 Inc(StartedVU);
 Inc(G^.Started);
 V^.Iter:=1;
 V^.StepIdx:=G^.FirstStep;
 V^.State:=vsReady;
 V^.TimerDone:=False;
 If Not ReadCsvFor(V)Then V^.StopNow:=True;
End;

Function VUNewIteration(V:PVU):Boolean;
Var
 G:PGroup;
Begin
 G:=Groups[V^.Group];
 VUNewIteration:=False;
 CloseTransaction(V);
 Inc(V^.Iter);
 If(G^.Loops>0)and(V^.Iter>G^.Loops)Then Exit;
 V^.StepIdx:=G^.FirstStep;
 If Not ReadCsvFor(V)Then Exit;
 VUNewIteration:=True;
End;

Procedure StartSampler(V:PVU;S:PStep);
Begin
 If S^.LabelIdx>0 Then V^.LabelIdx:=S^.LabelIdx
                  Else V^.LabelIdx:=LabelGet(Subst(V,S^.Name),False);
 V^.T0:=NowMs;
 V^.TFirst:=0;
 V^.ConnMs:=0;
 V^.RecvBytes:=0;
 V^.SentBytes:=0;
 V^.Status:=0;
 V^.StatusMsg:='';
 V^.HdrLen:=0;
 V^.HdrDone:=False;
 V^.BodyLen:=0;
 V^.ErrMsg:='';
 V^.IsTcp:=False;
 V^.UseWorker:=False;
 V^.WinAccum:=0;
 V^.WinLat:=-1;
 V^.Url:='';
 Case S^.Kind of
  skFile:RunFile(V,S);
  skExec:RunExec(V,S);
  skDns:RunDns(V,S);
  {$IFDEF PMNET}
  skHttp:StartHttp(V,S);
  skTcp:StartTcp(V,S);
  {$ELSE}
  skHttp,skTcp:CompleteSample(V,False,0,'Non HTTP response code: UnsupportedOperationException',
                 'Non HTTP response message: reseau non disponible sous DOS',
                 'Le reseau TCP/IP n''est pas disponible sous DOS');
  {$ENDIF}
 End;
End;

 { Execute les elements du plan jusqu'au prochain echantillonneur }
Procedure VUAdvance(V:PVU);
Var
 S,B:PStep;
 G:PGroup;
 D:Real;
 Guard:Integer;
 Sk:Boolean;
Begin
 G:=Groups[V^.Group];
 Guard:=0;
 While V^.State=vsReady do Begin
  Inc(Guard);
  If Guard>StepCount*2+20 Then Begin
   V^.State:=vsTimer;
   V^.WakeAt:=NowMs+1;
   Exit;
  End;
  If StopRequested or V^.StopNow or((V^.StopAt>0)and(NowMs>=V^.StopAt))Then Begin
   VUFinish(V);
   Exit;
  End;
  If V^.StepIdx>G^.LastStep Then Begin
   If Not VUNewIteration(V)Then Begin
    VUFinish(V);
    Exit;
   End;
   Continue;
  End;
  S:=Steps[V^.StepIdx];
   { Element desactive : il est ignore avec tout son contenu }
  If S^.Skip Then Begin
   If IsBlockBegin(S^.Kind)and(S^.TxMatch>0)Then V^.StepIdx:=S^.TxMatch+1
                                            Else Inc(V^.StepIdx);
   Continue;
  End;
  If S^.Kind=skTxEnd Then Begin
   CloseTransaction(V);
   Inc(V^.StepIdx);
   Continue;
  End;
   { Fin d'un controleur logique }
  If S^.Kind=skCtlEnd Then Begin
   B:=NIL;
   If S^.TxMatch>0 Then B:=Steps[S^.TxMatch];
   If B=NIL Then Inc(V^.StepIdx) Else
   If B^.Kind=skLoop Then Begin
    Inc(V^.LoopCnt[B^.Depth]);
    If(B^.Size<0)or(V^.LoopCnt[B^.Depth]<B^.Size)Then V^.StepIdx:=S^.TxMatch+1
                                                 Else Inc(V^.StepIdx);
   End
    Else
   If B^.Kind=skWhile Then Begin
    V^.Back:=True;
    V^.StepIdx:=S^.TxMatch;
   End
    Else
   Inc(V^.StepIdx);
   Continue;
  End;
  Sk:=(S^.Once and(V^.Iter>1))or((PS(S^.Cond)<>'')and Not EvalCond(V,PS(S^.Cond)));
  Case S^.Kind of
   skOnce:Sk:=V^.Iter>1;
   skLoop:Sk:=Sk or(S^.Size=0);
   skWhile:If PS(S^.Cond)=''Then Sk:=V^.Back and Not V^.LastOk;
  End;
  If S^.Kind=skWhile Then V^.Back:=False;
  If Sk Then Begin
   If IsBlockBegin(S^.Kind)and(S^.TxMatch>0)Then V^.StepIdx:=S^.TxMatch+1
                                            Else Inc(V^.StepIdx);
   Continue;
  End;
  If S^.Kind in[skOnce,skIf,skLoop,skWhile,skSimple]Then Begin
   If S^.Kind=skLoop Then V^.LoopCnt[S^.Depth]:=0;
   Inc(V^.StepIdx);
   Continue;
  End;
  If S^.Kind=skTxBegin Then Begin
   CloseTransaction(V);
   V^.TxActive:=True;
   V^.TxStart:=NowMs;
   V^.TxOk:=True;
   V^.TxBytes:=0;
   V^.TxSent:=0;
   V^.TxCount:=0;
   V^.TxFail:=0;
   V^.TxMsg:='';
   If S^.LabelIdx>0 Then V^.TxLabel:=S^.LabelIdx
                    Else V^.TxLabel:=LabelGet(Subst(V,S^.Name),True);
   Inc(V^.StepIdx);
   Continue;
  End;
  If S^.Kind=skPause Then Begin
   If Not V^.TimerDone Then Begin
    V^.TimerDone:=True;
    V^.State:=vsTimer;
    V^.WakeAt:=NowMs+S^.Size;
    Exit;
   End;
   V^.TimerDone:=False;
   Inc(V^.StepIdx);
   Continue;
  End;
  If Not V^.TimerDone Then Begin
   D:=ComputeDelay(V,S);
   If D>=1 Then Begin
    V^.TimerDone:=True;
    V^.State:=vsTimer;
    V^.WakeAt:=NowMs+D;
    Exit;
   End;
  End;
  V^.TimerDone:=False;
  StartSampler(V,S);
  Exit;
 End;
End;

{ -------------------------------------------------------------------
  Execution du test
  ------------------------------------------------------------------- }

Procedure FreeVUs;
Var
 I,J:LongInt;
Begin
 For I:=1 to VUCount do If VUs[I]<>NIL Then Begin
  CloseConn(VUs[I]);
  FreeBuffers(VUs[I]);
  For J:=1 to MaxVars do FreePStr(VUs[I]^.Vars[J]);
  FreePStr(VUs[I]^.Cookies);
  {$IFDEF WINDOWS}
   If VUs[I]^.WReq<>NIL Then FreeMem(VUs[I]^.WReq,SizeOf(TWinReq));
  {$ENDIF}
  Dispose(VUs[I]);
  VUs[I]:=NIL;
 End;
 VUCount:=0;
End;

Procedure ActivateGroup(G:Integer;Now:Real);
Var
 I:LongInt;
Begin
 Groups[G]^.Activated:=True;
 Groups[G]^.ActivateAt:=Now;
 Groups[G]^.NextPace:=Now;
 For I:=1 to VUCount do If VUs[I]^.Group=G Then Begin
  VUs[I]^.WakeAt:=Now+VUs[I]^.RelWake;
  If VUs[I]^.RelStop>0 Then VUs[I]^.StopAt:=Now+VUs[I]^.RelStop
                       Else VUs[I]^.StopAt:=0;
 End;
End;

Function PrepareRun:Boolean;
Var
 G,I:Integer;
 T:LongInt;
 V:PVU;
 C:PCsv;
Begin
 PrepareRun:=False;
 If Not PlanLoaded Then Begin
  WriteLn('Aucun plan de test charge.');
  Exit;
 End;
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  If OvThreads>0 Then Threads:=OvThreads;
  If OvLoops<>0 Then Loops:=OvLoops;
  If OvRampUp>=0 Then RampUp:=OvRampUp;
  If OvDuration>0 Then Begin
   Duration:=OvDuration;
   If OvLoops=0 Then Loops:=-1;
  End;
 End;
 If ValidatePlan>0 Then Begin
  WriteLn('Le plan de test contient des erreurs : execution annulee.');
  Exit;
 End;
 ClearResults;
 FreeVUs;
 C:=CsvList;
 While C<>NIL do Begin
  If C^.IsOpen Then Close(C^.F);
  C^.IsOpen:=False;
  C^.AtEnd:=False;
  C:=C^.Next;
 End;
 For I:=1 to StepCount do With Steps[I]^ do Begin
  LabelIdx:=-1;
  If(Kind in[skHttp,skTcp,skFile,skExec,skDns,skTxBegin])and(Pos('${',Name)=0)and Not Skip Then
   LabelIdx:=LabelGet(Name,Kind=skTxBegin);
 End;
 ActiveVU:=0;
 StartedVU:=0;
 FinishedVU:=0;
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  Started:=0;
  Finished:=0;
  Activated:=False;
  NextPace:=0;
  If Not Disabled Then For T:=1 to Threads do Begin
   If VUCount>=MaxVU Then Begin
    WriteLn('Nombre maximal d''unites virtuelles atteint (',MaxVU,').');
    Threads:=T-1;
    Break;
   End;
   New(V);
   FillChar(V^,SizeOf(TVU),0);
   Inc(VUCount);
   VUs[VUCount]:=V;
   V^.Num:=VUCount;
   V^.GNum:=T;
   V^.Group:=G;
   V^.State:=vsWaitStart;
   V^.Sock:=-1;
   V^.LabelIdx:=1;
   V^.RelWake:=Delay*1000.0+RampUp*1000.0*(T-1)/Threads;
   If Duration>0 Then V^.RelStop:=Delay*1000.0+Duration*1000.0
                 Else V^.RelStop:=0;
   V^.WakeAt:=1E30;
  End;
 End;
 PrepareRun:=True;
End;

Function RunTest:Boolean;
Var
 SaveJtlName:String;
 I,K:LongInt;
 G:Integer;
 V:PVU;
 Now,NextWake:Real;
 AllDone,AnyReady,Prev:Boolean;
Begin
 RunTest:=False;
 If Not PrepareRun Then Exit;
 StopSignal:=0;
 StopRequested:=False;
 AbortTest:=False;
 GlobalCounter:=0;
 SaveJtlName:=JtlName;
 If JtlName=''Then JtlName:=ListenerFile(lkWriter);
 OpenOutputs;
 EpochNow(EpochSec,EpochMs);
 StartDateStr:=DateTimeStr;
 TimerBase:=RawMs;
 LastSummary:=0;
 If Not Quiet Then Begin
  WriteLn('Debut du test "',PlanName,'" le ',StartDateStr,' : ',VUCount,' unite(s) virtuelle(s), ',
          GroupCount,' groupe(s).');
  {$IFDEF MSDOS}
   WriteLn('Appuyez sur Echap pour arreter le test.');
  {$ELSE}
   WriteLn('Appuyez sur Ctrl+C pour arreter le test (deux fois pour l''interrompre).');
  {$ENDIF}
 End;
 InstallStopHandler;
 For G:=1 to GroupCount do If Not SerialGroups or(G=1)Then ActivateGroup(G,0);
 Repeat
  Now:=NowMs;
  If(StopSignal>0)and Not StopRequested Then Begin
   StopRequested:=True;
   If Not Quiet Then WriteLn('Arret demande : fin des echantillons en cours...');
  End;
  If(StopSignal>1)and Not AbortTest Then Begin
   AbortTest:=True;
   If Not Quiet Then WriteLn('Interruption immediate du test.');
  End;
  AllDone:=True;
  AnyReady:=False;
  NextWake:=Now+100;
  {$IFDEF PMNET}
   PollClear;
  {$ENDIF}
  For I:=1 to VUCount do Begin
   V:=VUs[I];
   If V^.State=vsDone Then Continue;
   AllDone:=False;
   Case V^.State of
    vsWaitStart:Begin
     If StopRequested Then VUFinish(V) Else
     If Now>=V^.WakeAt Then VUStartRun(V) Else
     If V^.WakeAt<NextWake Then NextWake:=V^.WakeAt;
    End;
    vsTimer:Begin
     If StopRequested or(Now>=V^.WakeAt)or((V^.StopAt>0)and(Now>=V^.StopAt))Then V^.State:=vsReady
      Else
     If V^.WakeAt<NextWake Then NextWake:=V^.WakeAt;
    End;
    vsWorker:Begin
     {$IFDEF WINDOWS}
      WinHttpsCheck(V);
      If V^.State=vsWorker Then Begin
       If Now+2<NextWake Then NextWake:=Now+2;
      End;
     {$ENDIF}
    End;
    vsConnect,vsProxy,vsTls,vsSend,vsRecv:Begin
     {$IFDEF PMNET}
      If AbortTest Then SampleFail(V,'InterruptedException','Test interrompu') Else
      If Now>=V^.Deadline Then VUTimeout(V)
       Else
      Begin
       PollAdd(V^.Sock,V^.PollEv,I);
       If V^.Deadline<NextWake Then NextWake:=V^.Deadline;
      End;
     {$ENDIF}
    End;
   End;
   If V^.State=vsReady Then Begin
    VUAdvance(V);
    If V^.State=vsReady Then AnyReady:=True;
    {$IFDEF PMNET}
    If V^.State in[vsConnect,vsProxy,vsTls,vsSend,vsRecv]Then Begin
     PollAdd(V^.Sock,V^.PollEv,I);
     If V^.Deadline<NextWake Then NextWake:=V^.Deadline;
    End;
    {$ENDIF}
    If(V^.State=vsTimer)and(V^.WakeAt<NextWake)Then NextWake:=V^.WakeAt;
    If V^.State=vsWorker Then NextWake:=Now;
   End;
  End;
  If AllDone Then Break;
   { Groupes consecutifs }
  If SerialGroups Then For G:=2 to GroupCount do If Not Groups[G]^.Activated Then Begin
   Prev:=Groups[G-1]^.Activated and(Groups[G-1]^.Disabled or
         (Groups[G-1]^.Finished>=Groups[G-1]^.Threads));
   If Prev Then ActivateGroup(G,NowMs);
   Break;
  End;
  K:=Round(NextWake-NowMs);
  If AnyReady or(K<0)Then K:=0;
  If K>100 Then K:=100;
  {$IFDEF PMNET}
   If NetPoll(K)>0 Then Begin
    For I:=1 to PollN do If PollR[I]<>0 Then Begin
     V:=VUs[PollV[I]];
     If V^.Sock=PollS[I]Then VUOnIO(V,PollR[I]);
    End;
   End;
  {$ELSE}
   SleepMs(K);
  {$ENDIF}
  PollKeyboard;
  SummaryTick(False);
  {$IFDEF PMGUI}
   If GuiActive Then GuiPump;
  {$ENDIF}
 Until False;
 TestEndMs:=NowMs;
 EndDateStr:=DateTimeStr;
 RemoveStopHandler;
 SummaryTick(True);
 FreeVUs;
 CloseOutputs;
 JtlName:=SaveJtlName;
 HaveResults:=True;
 ResultSource:='Test "'+PlanName+'" du '+StartDateStr;
 If Not Quiet Then Begin
  WriteLn('Fin du test le ',EndDateStr,' (duree ',FmtDuration(TestEndMs),').');
  If SamplesLost>0 Then WriteLn('Avertissement : ',SamplesLost,
    ' echantillon(s) non conserve(s) en memoire (statistiques globales exactes, centiles approximatifs).');
 End;
 RunTest:=True;
End;

{ ====================================================================
  Rapports : statistiques agregees, APDEX, graphiques (console, SVG,
  GDI sous Windows, VGA sous DOS) et tableau de bord HTML.
  ==================================================================== }

Const
 SeriesColors:Array[1..MaxSeries] of Byte=(9,12,10,13,6,3);
 RGBHex:Array[0..15] of String[7]=(
  '#222222','#1f3a93','#2e7d32','#00838f','#c62828','#6a1b9a','#ef6c00','#dcdcdc',
  '#757575','#1e88e5','#43a047','#26c6da','#e53935','#8e24aa','#fdd835','#ffffff');

Var
 ChCnt:Array[1..MaxSeries,0..MaxPts] of LongInt;
 ChLbl:Array[1..MaxSeries] of Integer;
 GrPolyX,GrPolyY:LongInt;
 GrPolyFirst:Boolean;
 GrPolyColor:Byte;

{ -------------------------------------------------------------------
  Statistiques derivees
  ------------------------------------------------------------------- }

Function StatAvg(Var L:TLabelStat):Real;
Begin
 If L.Count>0 Then StatAvg:=L.SumElapsed/L.Count
              Else StatAvg:=0;
End;

Function StatErrPct(Var L:TLabelStat):Real;
Begin
 If L.Count>0 Then StatErrPct:=L.Errors*100.0/L.Count
              Else StatErrPct:=0;
End;

Function StatSpanSec(Var L:TLabelStat):Real;
Var
 S:Real;
Begin
 If L.Count=0 Then S:=1
              Else S:=(L.LastEnd-L.FirstTS)/1000.0;
 If S<0.001 Then S:=0.001;
 StatSpanSec:=S;
End;

Function StatRate(Var L:TLabelStat):Real;
Begin
 StatRate:=L.Count/StatSpanSec(L);
End;

Function StatStdDev(Var L:TLabelStat):Real;
Var
 A,V:Real;
Begin
 If L.Count<2 Then StatStdDev:=0
  Else
 Begin
  A:=L.SumElapsed/L.Count;
  V:=L.SumSq/L.Count-A*A;
  If V<0 Then V:=0;
  StatStdDev:=Sqrt(V);
 End;
End;

 { APDEX d'une etiquette (0 = toutes hors transactions) }
Function Apdex(Lbl:Integer):Real;
Var
 I,N:LongInt;
 Sat,Tol:Real;
 S:TSample;
Begin
 N:=0;
 Sat:=0;
 Tol:=0;
 For I:=0 to SampleCount-1 do Begin
  GetSample(I,S);
  If((Lbl=0)and Not Labels[S.Lbl].IsTx)or(S.Lbl=Lbl)Then Begin
   Inc(N);
   If S.Ok Then Begin
    If S.Elapsed<=ApdexT Then Sat:=Sat+1 Else
    If S.Elapsed<=ApdexF Then Tol:=Tol+1;
   End;
  End;
 End;
 If N=0 Then Apdex:=0
        Else Apdex:=(Sat+Tol/2)/N;
End;

Function ApdexRating(A:Real):String;
Begin
 If A>=0.94 Then ApdexRating:='Excellent' Else
 If A>=0.85 Then ApdexRating:='Bon' Else
 If A>=0.70 Then ApdexRating:='Passable' Else
 If A>=0.50 Then ApdexRating:='Mediocre'
            Else ApdexRating:='Inacceptable';
End;

Function MaxEndTS:LongInt;
Var
 I:Integer;
 M:LongInt;
Begin
 M:=Total.LastEnd;
 For I:=1 to LabelCount do If Labels[I].LastEnd>M Then M:=Labels[I].LastEnd;
 MaxEndTS:=M;
End;

{ -------------------------------------------------------------------
  Rapport agrege en mode console (Aggregate Report)
  ------------------------------------------------------------------- }

Procedure PrintStatRow(Var L:TLabelStat;Lbl:Integer);
Var
 N:LongInt;
Begin
 N:=HistBuild(Lbl);
 If L.Count=0 Then L.MinE:=0;
 WriteLn(PadR(Copy(L.Name,1,22),22),PadL(IStr(L.Count),8),PadL(RStr(StatAvg(L),0),7),
         PadL(IStr(HistPct(N,50)),7),PadL(IStr(HistPct(N,90)),7),PadL(IStr(HistPct(N,95)),7),
         PadL(IStr(HistPct(N,99)),7),PadL(IStr(L.MinE),6),PadL(IStr(L.MaxE),7),
         PadL(RStr(StatErrPct(L),2)+'%',8),PadL(RStr(StatRate(L),1),9),
         PadL(RStr(L.SumBytes/1024.0/StatSpanSec(L),1),8));
End;

Procedure PrintAggregate;
Var
 I:Integer;
 A:Real;
Begin
 WriteLn;
 WriteLn('RAPPORT AGREGE (temps en millisecondes)');
 WriteLn(PadR('Etiquette',22),PadL('Echant.',8),PadL('Moy.',7),PadL('Med.',7),PadL('90%',7),
         PadL('95%',7),PadL('99%',7),PadL('Min',6),PadL('Max',7),PadL('Erreur',8),
         PadL('Debit/s',9),PadL('Ko/s',8));
 WriteLn(Dashes(103));
 For I:=1 to LabelCount do If Labels[I].Count>0 Then PrintStatRow(Labels[I],I);
 WriteLn(Dashes(103));
 PrintStatRow(Total,0);
 If Total.Count>0 Then Begin
  A:=Apdex(0);
  WriteLn;
  WriteLn('APDEX (T=',ApdexT,' ms, F=',ApdexF,' ms) : ',RStr(A,3),' - ',ApdexRating(A));
  WriteLn('Ecart type : ',RStr(StatStdDev(Total),1),' ms   Latence moyenne : ',
          RStr(Total.SumLatency/Total.Count,1),' ms   Connexion moyenne : ',
          RStr(Total.SumConnect/Total.Count,1),' ms');
  WriteLn('Octets recus : ',RStr(Total.SumBytes,0),'   Octets envoyes : ',RStr(Total.SumSent,0),
          '   Unites actives max : ',MaxThreadsSeen);
 End;
 If ErrCount>0 Then Begin
  WriteLn;
  WriteLn('ERREURS');
  For I:=1 to ErrCount do If I<=15 Then
   WriteLn(PadL(IStr(Errs[I].Count),7),'  ',Copy(Labels[Errs[I].Lbl].Name,1,24),' : ',
           Copy(Errs[I].Code,1,60),' ',Copy(Errs[I].Msg,1,70));
  If ErrCount>15 Then WriteLn('  ... ',ErrCount-15,' autre(s) type(s) d''erreur');
  If ErrOther>0 Then WriteLn('  ... ',ErrOther,' autre(s) erreur(s) non classee(s)');
 End;
End;

Function WriteAggregateCsv(Const FileName:String):Boolean;
Var
 F:Text;
 I:Integer;

 Procedure Row(Var L:TLabelStat;Lbl:Integer);
 Var
  N:LongInt;
 Begin
  N:=HistBuild(Lbl);
  If L.Count=0 Then L.MinE:=0;
  WriteLn(F,CsvQ(L.Name),',',L.Count,',',Round(StatAvg(L)),',',HistPct(N,50),',',HistPct(N,90),',',
          HistPct(N,95),',',HistPct(N,99),',',L.MinE,',',L.MaxE,',',RStr(StatErrPct(L),3),'%,',
          RStr(StatRate(L),3),',',RStr(L.SumBytes/1024.0/StatSpanSec(L),2),',',
          RStr(L.SumSent/1024.0/StatSpanSec(L),2));
 End;

Begin
 WriteAggregateCsv:=False;
 Assign(F,FileName);
 {$I-}Rewrite(F);{$I+}
 If IOResult<>0 Then Exit;
 WriteLn(F,'Label,# Samples,Average,Median,90% Line,95% Line,99% Line,Min,Max,Error %,',
         'Throughput,Received KB/sec,Sent KB/sec');
 For I:=1 to LabelCount do If Labels[I].Count>0 Then Row(Labels[I],I);
 Row(Total,0);
 Close(F);
 WriteAggregateCsv:=True;
End;

{ -------------------------------------------------------------------
  Preparation des donnees des graphiques
  ------------------------------------------------------------------- }

Function NiceBucket(Span:LongInt;MaxPoints:Integer):LongInt;
Const
 Steps:Array[1..17] of LongInt=(200,500,1000,2000,5000,10000,15000,30000,60000,120000,
                                300000,600000,900000,1800000,3600000,7200000,14400000);
Var
 I:Integer;
Begin
 For I:=1 to 17 do If Span div Steps[I]<MaxPoints Then Begin
  NiceBucket:=Steps[I];
  Exit;
 End;
 NiceBucket:=Span div MaxPoints+1;
End;

Procedure ChReset(Const Title,YUnit:String;XKind:Byte;Bars:Boolean);
Var
 S,I:Integer;
Begin
 ChTitle:=Title;
 ChYUnit:=YUnit;
 ChXKind:=XKind;
 ChBucket:=0;
 ChBars:=Bars;
 ChNS:=0;
 ChN:=0;
 For S:=1 to MaxSeries do Begin
  ChSName[S]:='';
  ChColor[S]:=SeriesColors[S];
  ChLbl[S]:=0;
  For I:=0 to MaxPts do Begin
   ChData[S,I]:=0;
   ChCnt[S,I]:=0;
  End;
 End;
End;

 { Choisit les etiquettes les plus frequentes (hors transactions) }
Procedure PickTopLabels(MaxN:Integer;First:Integer);
Var
 I,J,K:Integer;
 Used:Boolean;
Begin
 For J:=First to First+MaxN-1 do If J<=MaxSeries Then Begin
  ChLbl[J]:=0;
  For I:=1 to LabelCount do If Not Labels[I].IsTx and(Labels[I].Count>0)Then Begin
   Used:=False;
   For K:=1 to J-1 do If ChLbl[K]=I Then Used:=True;
   If Not Used and((ChLbl[J]=0)or(Labels[I].Count>Labels[ChLbl[J]].Count))Then ChLbl[J]:=I;
  End;
  If ChLbl[J]=0 Then Exit;
  ChNS:=J;
  ChSName[J]:=Copy(Labels[ChLbl[J]].Name,1,40);
 End;
End;

Procedure PrepTimeSeries(Kind:Byte;MaxPoints:Integer;Detail:Boolean);
Var
 Span,B,I,Idx:LongInt;
 S:TSample;
 K:Integer;
 Sec:Real;
Begin
 If MaxPoints>MaxPts Then MaxPoints:=MaxPts;
 If MaxPoints<2 Then MaxPoints:=2;
 Span:=MaxEndTS;
 If Span<1000 Then Span:=1000;
 B:=NiceBucket(Span,MaxPoints);
 Case Kind of
  gkRespTime:ChReset('Temps de reponse dans le temps','ms',0,Not Detail);
  gkThroughput:ChReset('Transactions par seconde','tps',0,Not Detail);
  gkThreads:ChReset('Unites virtuelles actives','unites',0,Not Detail);
  gkBytes:ChReset('Debit reseau','Ko/s',0,Not Detail);
 End;
 ChBucket:=B;
 ChN:=Span div B+1;
 If ChN>MaxPoints Then ChN:=MaxPoints;
 For I:=0 to ChN-1 do ChXv[I]:=1.0*I*B;
 Case Kind of
  gkRespTime:Begin
   ChNS:=1;
   ChSName[1]:='Ensemble';
   ChLbl[1]:=0;
   If Detail Then PickTopLabels(5,2);
  End;
  gkThroughput:Begin
   ChNS:=2;
   ChSName[1]:='Succes';
   ChSName[2]:='Erreurs';
   ChColor[1]:=10;
   ChColor[2]:=12;
  End;
  gkThreads:Begin
   ChNS:=1;
   ChSName[1]:='Unites actives';
  End;
  gkBytes:Begin
   ChNS:=2;
   ChSName[1]:='Recus';
   ChSName[2]:='Envoyes';
  End;
 End;
 For I:=0 to SampleCount-1 do Begin
  GetSample(I,S);
  Idx:=S.TS div B;
  If Idx<0 Then Idx:=0;
  If Idx>=ChN Then Idx:=ChN-1;
  Case Kind of
   gkRespTime:Begin
    If Not Labels[S.Lbl].IsTx Then Begin
     ChData[1,Idx]:=ChData[1,Idx]+S.Elapsed;
     Inc(ChCnt[1,Idx]);
    End;
    For K:=2 to ChNS do If ChLbl[K]=S.Lbl Then Begin
     ChData[K,Idx]:=ChData[K,Idx]+S.Elapsed;
     Inc(ChCnt[K,Idx]);
    End;
   End;
   gkThroughput:If Not Labels[S.Lbl].IsTx Then Begin
    Idx:=(S.TS+S.Elapsed)div B;
    If Idx>=ChN Then Idx:=ChN-1;
    If S.Ok Then ChData[1,Idx]:=ChData[1,Idx]+1
            Else ChData[2,Idx]:=ChData[2,Idx]+1;
   End;
   gkThreads:Begin
    If S.Active>ChData[1,Idx]Then ChData[1,Idx]:=S.Active;
   End;
   gkBytes:If Not Labels[S.Lbl].IsTx Then Begin
    ChData[1,Idx]:=ChData[1,Idx]+S.Bytes;
    ChData[2,Idx]:=ChData[2,Idx]+S.Sent;
   End;
  End;
 End;
 For I:=0 to ChN-1 do Begin
  Sec:=B/1000.0;
   { Le dernier intervalle est souvent incomplet : debit sur sa duree reelle }
  If(I=ChN-1)and(Span-1.0*I*B>0)and(Span-1.0*I*B<B)Then Sec:=(Span-1.0*I*B)/1000.0;
  If Sec<0.05 Then Sec:=0.05;
  Case Kind of
  gkRespTime:For K:=1 to ChNS do Begin
   If ChCnt[K,I]>0 Then ChData[K,I]:=ChData[K,I]/ChCnt[K,I]
                   Else ChData[K,I]:=-1;
  End;
  gkThroughput:Begin
   ChData[1,I]:=ChData[1,I]/Sec;
   ChData[2,I]:=ChData[2,I]/Sec;
  End;
  gkBytes:Begin
   ChData[1,I]:=ChData[1,I]/1024.0/Sec;
   ChData[2,I]:=ChData[2,I]/1024.0/Sec;
  End;
  End;
 End;
 If Not Detail and(Kind in[gkThroughput,gkBytes])Then ChNS:=1;
End;

Procedure PrepPercentiles(MaxPoints:Integer;Detail:Boolean);
Var
 N:LongInt;
 I,K,StepP:Integer;
Begin
 ChReset('Centiles des temps de reponse','ms',1,False);
 If MaxPoints>=101 Then StepP:=1 Else
 If MaxPoints>=51 Then StepP:=2 Else
 If MaxPoints>=21 Then StepP:=5
                  Else StepP:=10;
 ChN:=100 div StepP+1;
 For I:=0 to ChN-1 do ChXv[I]:=I*StepP;
 ChNS:=1;
 ChSName[1]:='Ensemble';
 ChLbl[1]:=0;
 If Detail Then PickTopLabels(4,2);
 For K:=1 to ChNS do Begin
  If K=1 Then N:=HistBuild(0)
         Else N:=HistBuild(ChLbl[K]);
  For I:=0 to ChN-1 do Begin
   If I=0 Then ChData[K,I]:=HistPct(N,0.0001)
          Else ChData[K,I]:=HistPct(N,I*StepP);
  End;
 End;
End;

Procedure PrepDistribution(MaxPoints:Integer);
Var
 N,I,W,Mx,Idx:LongInt;
 S:TSample;
 Bins:Integer;
Begin
 ChReset('Distribution des temps de reponse','echantillons',2,True);
 N:=HistBuild(0);
 Mx:=HistPct(N,99.5);
 If Mx<1 Then Mx:=1;
 Bins:=20;
 If MaxPoints<Bins Then Bins:=MaxPoints;
 W:=(Mx+Bins-1)div Bins;
 If W<1 Then W:=1;
 If W>10 Then W:=((W+4)div 5)*5;
 If W>100 Then W:=((W+49)div 50)*50;
 ChN:=Bins+1;
 ChNS:=1;
 ChSName[1]:='Echantillons';
 For I:=0 to ChN-1 do ChXv[I]:=1.0*I*W;
 For I:=0 to SampleCount-1 do Begin
  GetSample(I,S);
  If Not Labels[S.Lbl].IsTx Then Begin
   Idx:=S.Elapsed div W;
   If Idx>=ChN Then Idx:=ChN-1;
   ChData[1,Idx]:=ChData[1,Idx]+1;
  End;
 End;
End;

Procedure PrepChart(Kind:Byte;MaxPoints:Integer;Detail:Boolean);
Begin
 Case Kind of
  gkRespTime,gkThroughput,gkThreads,gkBytes:PrepTimeSeries(Kind,MaxPoints,Detail);
  gkPercentiles:PrepPercentiles(MaxPoints,Detail);
  gkDistribution:PrepDistribution(MaxPoints);
 End;
End;

{ -------------------------------------------------------------------
  Primitives graphiques (texte, SVG, unite Graph)
  ------------------------------------------------------------------- }

Procedure TextPlot(X,Y:LongInt;Ch:Char);
Begin
 If(X<0)or(X>79)or(Y<0)or(Y>23)Then Exit;
 While Length(TextCanvas[Y])<=X do TextCanvas[Y]:=TextCanvas[Y]+' ';
 TextCanvas[Y][X+1]:=Ch;
End;

Procedure GrLine(X1,Y1,X2,Y2:LongInt;C:Byte);
Var
 DX,DY,SX,SY,Err,E2:LongInt;
 Ch:Char;
Begin
 Case GrBackend of
  gbSvg:Begin
   Write(SvgOut^,'<line x1="',X1,'" y1="',Y1,'" x2="',X2,'" y2="',Y2,'" stroke="',RGBHex[C],'"');
   If C in[clGrid]Then Write(SvgOut^,' stroke-dasharray="3,3"');
   If Not(C in[clGrid,clAxis,clBlack])Then Write(SvgOut^,' stroke-width="2"');
   WriteLn(SvgOut^,'/>');
  End;
  {$IFDEF PMGUI}
  gbBgi:Begin
   SetColor(C);
   If C=clGrid Then SetLineStyle(DottedLn,0,NormWidth);
   Line(X1,Y1,X2,Y2);
   If C=clGrid Then SetLineStyle(SolidLn,0,NormWidth) Else
   If Not(C in[clAxis,clBlack])Then Begin
    If Abs(X2-X1)>=Abs(Y2-Y1)Then Line(X1,Y1+1,X2,Y2+1)
                             Else Line(X1+1,Y1,X2+1,Y2);
   End;
  End;
  {$ENDIF}
  Else Begin
   If GrBackend=gbText Then Begin
    If Y1=Y2 Then Ch:='-' Else
    If X1=X2 Then Ch:='|'
             Else Ch:='*';
    If C=clGrid Then Exit;
   End
    Else
   Ch:=' ';
   DX:=Abs(X2-X1);
   DY:=-Abs(Y2-Y1);
   If X1<X2 Then SX:=1 Else SX:=-1;
   If Y1<Y2 Then SY:=1 Else SY:=-1;
   Err:=DX+DY;
   While True do Begin
    If GrBackend=gbText Then TextPlot(X1,Y1,Ch);
    If(X1=X2)and(Y1=Y2)Then Break;
    E2:=2*Err;
    If E2>=DY Then Begin
     Inc(Err,DY);
     Inc(X1,SX);
    End;
    If E2<=DX Then Begin
     Inc(Err,DX);
     Inc(Y1,SY);
    End;
   End;
  End;
 End;
End;

Procedure GrFill(X1,Y1,X2,Y2:LongInt;C:Byte);
Var
 X,Y:LongInt;
Begin
 If X2<X1 Then Begin X:=X1; X1:=X2; X2:=X; End;
 If Y2<Y1 Then Begin Y:=Y1; Y1:=Y2; Y2:=Y; End;
 Case GrBackend of
  gbSvg:WriteLn(SvgOut^,'<rect x="',X1,'" y="',Y1,'" width="',X2-X1+1,'" height="',Y2-Y1+1,
                '" fill="',RGBHex[C],'"/>');
  {$IFDEF PMGUI}
  gbBgi:Begin
   SetFillStyle(SolidFill,C);
   Bar(X1,Y1,X2,Y2);
  End;
  {$ENDIF}
  gbText:Begin
   If C=clWhite Then Exit;
   For Y:=Y1 to Y2 do For X:=X1 to X2 do Begin
    {$IFDEF UNIX}
     TextPlot(X,Y,'#');
    {$ELSE}
     TextPlot(X,Y,#219);
    {$ENDIF}
   End;
  End;
 End;
End;

Function GrTextW(Const S:String):LongInt;
Begin
 GrTextW:=Length(S)*GrCW;
End;

 { Align : 0 = gauche, 1 = centre, 2 = droite ; Y = haut du texte }
Procedure GrText(X,Y:LongInt;Const S:String;C:Byte;Align:Byte);
Var
 W,I:LongInt;
Begin
 W:=GrTextW(S);
 If Align=1 Then X:=X-W div 2 Else
 If Align=2 Then X:=X-W;
 Case GrBackend of
  gbSvg:Begin
   Write(SvgOut^,'<text x="',X,'" y="',Y+GrCH-3,'" fill="',RGBHex[C],'"');
   If C=clBlack Then Write(SvgOut^,' font-weight="bold"');
   WriteLn(SvgOut^,'>',HtmlAccents(HtmlEsc(S)),'</text>');
  End;
  {$IFDEF PMGUI}
  gbBgi:Begin
   SetColor(C);
   OutTextXY(X,Y+(GrCH-8)div 2,S);
  End;
  {$ENDIF}
  gbText:For I:=1 to Length(S)do TextPlot(X+I-1,Y,S[I]);
 End;
End;

Procedure GrPolyBegin(C:Byte);
Begin
 GrPolyFirst:=True;
 GrPolyColor:=C;
 If GrBackend=gbSvg Then
  Write(SvgOut^,'<polyline fill="none" stroke="',RGBHex[C],'" stroke-width="2" points="');
End;

Procedure GrPolyPoint(X,Y:LongInt);
Begin
 If GrBackend=gbSvg Then Write(SvgOut^,X,',',Y,' ') Else
 If GrPolyFirst Then Begin
  If GrBackend=gbText Then TextPlot(X,Y,'*');
 End
  Else
 GrLine(GrPolyX,GrPolyY,X,Y,GrPolyColor);
 GrPolyX:=X;
 GrPolyY:=Y;
 GrPolyFirst:=False;
End;

Procedure GrPolyEnd;
Begin
 If GrBackend=gbSvg Then WriteLn(SvgOut^,'"/>');
End;

{ -------------------------------------------------------------------
  Dessin d'un graphique complet
  ------------------------------------------------------------------- }

Function NiceStep(V:Real):Real;
Var
 P,F:Real;
Begin
 If V<=0 Then Begin
  NiceStep:=1;
  Exit;
 End;
 P:=1;
 While V>=10*P do P:=P*10;
 While V<P do P:=P/10;
 F:=V/P;
 If F<=1 Then NiceStep:=P Else
 If F<=2 Then NiceStep:=2*P Else
 If F<=2.5 Then NiceStep:=2.5*P Else
 If F<=5 Then NiceStep:=5*P
         Else NiceStep:=10*P;
End;

Function FmtXLabel(V:Real):String;
Var
 T:LongInt;
Begin
 Case ChXKind of
  0:If(ChBucket>0)and(ChBucket<1000)Then FmtXLabel:=RStr(V/1000,1)+'s' Else Begin
   T:=Round(V/1000);
   If T>=3600 Then FmtXLabel:=IStr(T div 3600)+'h'+Pad0((T div 60)mod 60,2)
              Else FmtXLabel:=Pad0(T div 60,2)+':'+Pad0(T mod 60,2);
  End;
  1:FmtXLabel:=RStr(V,0)+'%';
  Else FmtXLabel:=FmtAxis(V);
 End;
End;

Procedure DrawChart(X,Y,W,H:LongInt);
Var
 YMax,YStep,YTop,V:Real;
 S,I,NT,K,LabelEvery:Integer;
 PX1,PY1,PX2,PY2,XX,YY,BW,LegendH,TitleH,LX:LongInt;
 Valid:Boolean;
 TS:String;

 Function MapX(I:Integer):LongInt;
 Begin
  If ChBars Then MapX:=PX1+Round((PX2-PX1)*(I+0.5)/ChN) Else
  If ChN<=1 Then MapX:=PX1
            Else MapX:=PX1+Round((PX2-PX1)*1.0*I/(ChN-1));
 End;

 Function MapY(V:Real):LongInt;
 Begin
  If V>YTop Then V:=YTop;
  If V<0 Then V:=0;
  MapY:=PY2-Round((PY2-PY1)*V/YTop);
 End;

Begin
 YMax:=0;
 For S:=1 to ChNS do For I:=0 to ChN-1 do If ChData[S,I]>YMax Then YMax:=ChData[S,I];
 If YMax<=0 Then YMax:=1;
 YStep:=NiceStep(YMax/5);
 NT:=Trunc(YMax/YStep+0.999999);
 If NT<1 Then NT:=1;
 YTop:=YStep*NT;
 If GrBackend<>gbText Then GrFill(X,Y,X+W-1,Y+H-1,clWhite);
 TitleH:=GrCH+GrCH div 2;
 If GrBackend=gbText Then TitleH:=1;
 If(ChNS>1)and(GrBackend<>gbText)Then LegendH:=GrCH+6
                                 Else LegendH:=0;
 PX1:=X+GrTextW('0000.0k')+GrCW;
 PX2:=X+W-GrCW*2;
 PY1:=Y+TitleH+GrCH div 2;
 If GrBackend=gbText Then PY1:=Y+TitleH+1;
 If GrBackend=gbText Then PY2:=Y+H-2
                     Else PY2:=Y+H-LegendH-GrCH*2;
 TS:=ChTitle+' ('+ChYUnit+')';
 If GrTextW(TS)>W-4 Then Begin
  While(Length(TS)>4)and(GrTextW(TS+'..')>W-4)do Dec(TS[0]);
  TS:=TS+'..';
 End;
 GrText(X+W div 2,Y+1,TS,clBlack,1);
  { Grille et graduations }
 For K:=0 to NT do Begin
  YY:=PY2-Round((PY2-PY1)*1.0*K/NT);
  If(K>0)and(GrBackend<>gbText)Then GrLine(PX1,YY,PX2,YY,clGrid);
  If GrBackend=gbText Then GrText(PX1-1,YY,FmtAxis(YStep*K),clAxis,2)
                      Else GrText(PX1-GrCW div 2,YY-GrCH div 2,FmtAxis(YStep*K),clAxis,2);
 End;
  { Barres ou courbes }
 If ChBars Then Begin
  BW:=(PX2-PX1)div MaxL(ChN,1);
  For I:=0 to ChN-1 do Begin
   V:=ChData[1,I];
   If V>0 Then Begin
    XX:=PX1+Round((PX2-PX1)*1.0*I/ChN);
    If GrBackend=gbText Then GrFill(XX,MapY(V),XX+MaxL(BW-1,0),PY2-1,ChColor[1])
                        Else GrFill(XX+1,MapY(V),XX+MaxL(BW-2,1),PY2,ChColor[1]);
   End;
  End;
 End;
 For S:=1 to ChNS do If Not(ChBars and(S=1))Then Begin
  Valid:=False;
  For I:=0 to ChN-1 do Begin
   V:=ChData[S,I];
   If V<0 Then Begin
    If Valid Then GrPolyEnd;
    Valid:=False;
   End
    Else
   Begin
    If Not Valid Then GrPolyBegin(ChColor[S]);
    Valid:=True;
    GrPolyPoint(MapX(I),MapY(V));
   End;
  End;
  If Valid Then GrPolyEnd;
 End;
  { Axes }
 GrLine(PX1,PY1,PX1,PY2,clAxis);
 GrLine(PX1,PY2,PX2,PY2,clAxis);
  { Etiquettes de l'axe X }
 LabelEvery:=1;
 While(ChN div LabelEvery)*(GrTextW('00:00')+GrCW*2)>(PX2-PX1)do Inc(LabelEvery);
 I:=0;
 While I<ChN do Begin
  If GrBackend=gbText Then GrText(MapX(I),PY2+1,FmtXLabel(ChXv[I]),clAxis,1)
                      Else GrText(MapX(I),PY2+3,FmtXLabel(ChXv[I]),clAxis,1);
  Inc(I,LabelEvery);
 End;
  { Legende }
 If LegendH>0 Then Begin
  LX:=PX1;
  For S:=1 to ChNS do Begin
   GrFill(LX,Y+H-LegendH+2,LX+9,Y+H-LegendH+11,ChColor[S]);
   GrText(LX+14,Y+H-LegendH,ChSName[S],clAxis,0);
   LX:=LX+14+GrTextW(ChSName[S])+GrCW*2;
  End;
 End;
End;

 { Graphiques en mode texte dans la console }
Procedure PrintTextChart(Kind:Byte);
Var
 I:Integer;
Begin
 For I:=0 to 23 do TextCanvas[I]:='';
 GrBackend:=gbText;
 GrCW:=1;
 GrCH:=1;
 PrepChart(Kind,66,False);
 DrawChart(0,0,78,17);
 WriteLn;
 For I:=0 to 16 do WriteLn(TextCanvas[I]);
End;

Procedure PrintConsoleCharts;
Begin
 If SampleCount=0 Then Exit;
 PrintTextChart(gkRespTime);
 PrintTextChart(gkThroughput);
 PrintTextChart(gkPercentiles);
 PrintTextChart(gkDistribution);
End;

Procedure ShowReport;
Begin
 If Not HaveResults or(Total.Count+LabelCount=0)Then Begin
  WriteLn('Aucun resultat disponible.');
  Exit;
 End;
 PrintAggregate;
 If Not NoChart Then PrintConsoleCharts;
End;

{ -------------------------------------------------------------------
  Tableau de bord HTML (inspire du rapport HTML de JMeter)
  ------------------------------------------------------------------- }

Function HtmlReport(Const FileName:String):Boolean;
Var
 F:Text;
 I,J,K:Integer;
 N:LongInt;
 A,R:Real;
 Kind:Byte;
 Cls:String;
 Done:Array[1..MaxErrTypes] of Boolean;
 Cnt,ErrSum:LongInt;

 Procedure Card(Const Title,Value,Sub,Css:String);
 Begin
  WriteLn(F,'<div class="card ',Css,'"><div class="ct">',Title,'</div><div class="cv">',Value,
          '</div><div class="cs">',Sub,'</div></div>');
 End;

 Procedure StatRow(Var L:TLabelStat;Lbl:Integer;Bold:Boolean);
 Begin
  N:=HistBuild(Lbl);
  If L.Count=0 Then L.MinE:=0;
  If Bold Then Write(F,'<tr class="tot">')
          Else Write(F,'<tr>');
  Write(F,'<td class="l">',HtmlEsc(L.Name));
  If L.IsTx Then Write(F,' <span class="tx">transaction</span>');
  Write(F,'</td><td>',L.Count,'</td><td>',L.Errors,'</td>');
  If L.Errors>0 Then Write(F,'<td class="bad">')
                Else Write(F,'<td>');
  Write(F,RStr(StatErrPct(L),2),'%</td><td>',RStr(StatAvg(L),2),'</td><td>',L.MinE,'</td><td>',
        L.MaxE,'</td>');
  Write(F,'<td>',HistPct(N,50),'</td><td>',HistPct(N,90),'</td><td>',HistPct(N,95),'</td><td>',
        HistPct(N,99),'</td>');
  WriteLn(F,'<td>',RStr(StatRate(L),2),'</td><td>',RStr(L.SumBytes/1024.0/StatSpanSec(L),2),
          '</td><td>',RStr(L.SumSent/1024.0/StatSpanSec(L),2),'</td></tr>');
 End;

 Procedure ApdexRow(Lbl:Integer;Const Name:String);
 Begin
  A:=Apdex(Lbl);
  If A>=0.94 Then Cls:='good' Else
  If A>=0.70 Then Cls:='warn'
             Else Cls:='bad';
  WriteLn(F,'<tr><td class="',Cls,'">',RStr(A,3),'</td><td>',ApdexT,' ms</td><td>',ApdexF,
          ' ms</td><td class="l">',HtmlEsc(Name),'</td><td>',ApdexRating(A),'</td></tr>');
 End;

Begin
 HtmlReport:=False;
 Assign(F,FileName);
 {$I-}Rewrite(F);{$I+}
 If IOResult<>0 Then Begin
  WriteLn('Impossible de creer le rapport ',FileName);
  Exit;
 End;
 WriteLn(F,'<!DOCTYPE html>');
 WriteLn(F,'<html lang="fr"><head><meta charset="windows-1252">');
 WriteLn(F,'<meta name="viewport" content="width=device-width, initial-scale=1">');
 WriteLn(F,'<title>PMETER - Rapport de test de charge - ',HtmlEsc(PlanName),'</title>');
 WriteLn(F,'<style>');
 WriteLn(F,'body{font-family:Segoe UI,Arial,Helvetica,sans-serif;margin:0;background:#f3f5f8;color:#222}');
 WriteLn(F,'header{background:#1f3a93;color:#fff;padding:18px 28px}');
 WriteLn(F,'header h1{margin:0;font-size:24px}header p{margin:4px 0 0;opacity:.85}');
 WriteLn(F,'main{padding:20px 28px;max-width:1400px;margin:auto}');
 WriteLn(F,'h2{font-size:18px;border-bottom:2px solid #1f3a93;padding-bottom:4px;margin-top:32px}');
 WriteLn(F,'.cards{display:flex;flex-wrap:wrap;gap:14px}');
 WriteLn(F,'.card{background:#fff;border-radius:8px;padding:14px 18px;min-width:170px;flex:1;');
 WriteLn(F,'box-shadow:0 1px 3px rgba(0,0,0,.12);border-top:4px solid #1e88e5}');
 WriteLn(F,'.card.bad{border-top-color:#e53935}.card.good{border-top-color:#43a047}');
 WriteLn(F,'.card.warn{border-top-color:#ef6c00}');
 WriteLn(F,'.ct{font-size:12px;text-transform:uppercase;color:#666}.cv{font-size:26px;font-weight:600;margin:4px 0}');
 WriteLn(F,'.cs{font-size:12px;color:#888}');
 WriteLn(F,'table{border-collapse:collapse;width:100%;background:#fff;font-size:13px;');
 WriteLn(F,'box-shadow:0 1px 3px rgba(0,0,0,.12)}');
 WriteLn(F,'th{background:#e8edf5;padding:7px;text-align:right;white-space:nowrap}');
 WriteLn(F,'td{padding:6px 7px;border-top:1px solid #eee;text-align:right}');
 WriteLn(F,'th.l,td.l{text-align:left}tr.tot td{font-weight:700;background:#f7f9fc}');
 WriteLn(F,'td.bad{color:#c62828;font-weight:600}td.good{color:#2e7d32;font-weight:600}td.warn{color:#ef6c00;font-weight:600}');
 WriteLn(F,'.tx{font-size:10px;background:#8e24aa;color:#fff;border-radius:3px;padding:1px 4px}');
 WriteLn(F,'.charts{display:grid;grid-template-columns:repeat(auto-fit,minmax(560px,1fr));gap:16px}');
 WriteLn(F,'.chart{background:#fff;border-radius:8px;box-shadow:0 1px 3px rgba(0,0,0,.12);padding:6px}');
 WriteLn(F,'svg{width:100%;height:auto;font-family:Segoe UI,Arial,sans-serif;font-size:11px}');
 WriteLn(F,'.bar{display:flex;height:26px;border-radius:6px;overflow:hidden;background:#eee}');
 WriteLn(F,'.bar div{color:#fff;font-size:12px;line-height:26px;text-align:center;white-space:nowrap}');
 WriteLn(F,'footer{text-align:center;color:#888;font-size:12px;padding:24px}');
 WriteLn(F,'</style></head><body>');
 WriteLn(F,'<header><h1>Rapport de test de charge &ndash; ',HtmlEsc(PlanName),'</h1>');
 WriteLn(F,'<p>',HtmlEsc(ResultSource),'</p>');
 WriteLn(F,'<p>D&eacute;but : ',StartDateStr,' &nbsp; Fin : ',EndDateStr,' &nbsp; Dur&eacute;e : ',
         FmtDuration(MaxEndTS),'</p></header><main>');
  { Indicateurs }
 WriteLn(F,'<h2>Synth&egrave;se</h2><div class="cards">');
 Card('&Eacute;chantillons',IStr(Total.Count),IStr(LabelCount)+' &eacute;tiquette(s)','');
 If Total.Errors>0 Then Cls:='bad'
                   Else Cls:='good';
 Card('Erreurs',RStr(StatErrPct(Total),2)+'%',IStr(Total.Errors)+' &eacute;chec(s)',Cls);
 Card('Temps moyen',RStr(StatAvg(Total),0)+' ms','&eacute;cart type '+RStr(StatStdDev(Total),0)+' ms','');
 N:=HistBuild(0);
 Card('90e centile',IStr(HistPct(N,90))+' ms','m&eacute;diane '+IStr(HistPct(N,50))+' ms','');
 Card('D&eacute;bit',RStr(StatRate(Total),2)+'/s',RStr(StatRate(Total)*60,0)+' par minute','');
 Card('Re&ccedil;u',RStr(Total.SumBytes/1024.0/StatSpanSec(Total),1)+' Ko/s',
      RStr(Total.SumBytes/1048576.0,2)+' Mo au total','');
 A:=Apdex(0);
 If A>=0.94 Then Cls:='good' Else
 If A>=0.70 Then Cls:='warn'
            Else Cls:='bad';
 Card('APDEX',RStr(A,3),ApdexRating(A),Cls);
 Card('Unit&eacute;s',IStr(MaxThreadsSeen),'unit&eacute;s actives au maximum','');
 WriteLn(F,'</div>');
  { Succes / erreurs }
 WriteLn(F,'<h2>R&eacute;sum&eacute; des requ&ecirc;tes</h2><div class="bar">');
 If Total.Count>0 Then Begin
  R:=100.0-StatErrPct(Total);
  If R>0 Then WriteLn(F,'<div style="width:',RStr(R,2),'%;background:#43a047">R&eacute;ussite ',RStr(R,2),'%</div>');
  If Total.Errors>0 Then
   WriteLn(F,'<div style="width:',RStr(100-R,2),'%;background:#e53935">&Eacute;chec ',RStr(100-R,2),'%</div>');
 End;
 WriteLn(F,'</div>');
  { APDEX }
 WriteLn(F,'<h2>APDEX (Application Performance Index)</h2><table>');
 WriteLn(F,'<tr><th>APDEX</th><th>T (satisfaisant)</th><th>F (tol&eacute;rable)</th>',
         '<th class="l">&Eacute;tiquette</th><th>&Eacute;valuation</th></tr>');
 ApdexRow(0,'Total');
 For I:=1 to LabelCount do If Labels[I].Count>0 Then ApdexRow(I,Labels[I].Name);
 WriteLn(F,'</table>');
  { Statistiques }
 WriteLn(F,'<h2>Statistiques</h2><table>');
 WriteLn(F,'<tr><th class="l">&Eacute;tiquette</th><th>&Eacute;chant.</th><th>KO</th><th>Erreur %</th>',
         '<th>Moyenne</th><th>Min</th><th>Max</th><th>M&eacute;diane</th><th>90e</th><th>95e</th>',
         '<th>99e</th><th>Trans./s</th><th>Re&ccedil;u Ko/s</th><th>Envoy&eacute; Ko/s</th></tr>');
 StatRow(Total,0,True);
 For I:=1 to LabelCount do If Labels[I].Count>0 Then StatRow(Labels[I],I,False);
 WriteLn(F,'</table>');
 WriteLn(F,'<p style="font-size:12px;color:#666">Temps en millisecondes. Les transactions ne sont pas ',
         'incluses dans la ligne Total.</p>');
  { Erreurs }
 WriteLn(F,'<h2>Erreurs</h2>');
 If ErrCount=0 Then WriteLn(F,'<p>Aucune erreur.</p>')
  Else
 Begin
  WriteLn(F,'<table><tr><th class="l">Type d''erreur</th><th>Nombre</th><th>% des erreurs</th>',
          '<th>% de tous les &eacute;chantillons</th></tr>');
  ErrSum:=ErrOther;
  For I:=1 to ErrCount do Begin
   Done[I]:=False;
   Inc(ErrSum,Errs[I].Count);
  End;
  For I:=1 to ErrCount do If Not Done[I]Then Begin
   Cnt:=0;
   For J:=I to ErrCount do If Not Done[J]and(Errs[J].Code=Errs[I].Code)and(Errs[J].Msg=Errs[I].Msg)Then Begin
    Inc(Cnt,Errs[J].Count);
    Done[J]:=True;
   End;
   WriteLn(F,'<tr><td class="l">',HtmlEsc(Errs[I].Code),' / ',HtmlEsc(Errs[I].Msg),'</td><td>',Cnt,
           '</td><td>',RStr(Cnt*100.0/MaxL(ErrSum,1),2),'%</td><td>',
           RStr(Cnt*100.0/MaxL(Total.Count,1),2),'%</td></tr>');
  End;
  WriteLn(F,'</table>');
  WriteLn(F,'<h2>Erreurs par &eacute;chantillonneur</h2><table><tr><th class="l">&Eacute;tiquette</th>',
          '<th>&Eacute;chant.</th><th>Erreurs</th><th class="l">Erreur</th><th>Nombre</th></tr>');
  For I:=1 to LabelCount do If Labels[I].Errors>0 Then Begin
   K:=0;
   For J:=1 to ErrCount do If(Errs[J].Lbl=I)and(K<5)Then Begin
    Inc(K);
    If K=1 Then WriteLn(F,'<tr><td class="l">',HtmlEsc(Labels[I].Name),'</td><td>',Labels[I].Count,'</td><td>',
                        Labels[I].Errors,'</td>')
           Else WriteLn(F,'<tr><td></td><td></td><td></td>');
    WriteLn(F,'<td class="l">',HtmlEsc(Errs[J].Code),' / ',HtmlEsc(Errs[J].Msg),'</td><td>',
            Errs[J].Count,'</td></tr>');
   End;
  End;
  WriteLn(F,'</table>');
 End;
  { Graphiques }
 WriteLn(F,'<h2>Graphiques</h2><div class="charts">');
 GrBackend:=gbSvg;
 GrCW:=7;
 GrCH:=14;
 SvgOut:=@F;
 For Kind:=1 to gkLast do Begin
  WriteLn(F,'<div class="chart"><svg viewBox="0 0 640 320" xmlns="http://www.w3.org/2000/svg">');
  PrepChart(Kind,100,True);
  DrawChart(0,0,640,320);
  WriteLn(F,'</svg></div>');
 End;
 WriteLn(F,'</div>');
 If SamplesLost>0 Then
  WriteLn(F,'<p style="color:#c62828">',SamplesLost,' &eacute;chantillon(s) non conserv&eacute;(s) en m&eacute;moire : ',
          'graphiques et centiles calcul&eacute;s sur un sous-ensemble.</p>');
 WriteLn(F,'</main><footer>G&eacute;n&eacute;r&eacute; par PMETER ',PMeterVersion,
         ' le ',DateTimeStr,' &ndash; www.gladir.com/dev-cools</footer></body></html>');
 Close(F);
 HtmlReport:=True;
End;

{$IFDEF PMGUI}
Procedure GuiShowCharts;Forward;
{$ENDIF}

Procedure ShowGraphs;
Begin
 If Not HaveResults or(SampleCount=0)Then Begin
  WriteLn('Aucun resultat a afficher.');
  Exit;
 End;
 {$IFDEF PMGUI}
  GuiShowCharts;
 {$ELSE}
  PrintConsoleCharts;
  PrintTextChart(gkThreads);
  PrintTextChart(gkBytes);
 {$ENDIF}
End;

Procedure OpenInBrowser(Const FileName:String);
{$IFDEF WINDOWS}
Var
 Z:Array[0..255] of Char;
 I:Integer;
{$ENDIF}
Begin
 {$IFDEF WINDOWS}
  For I:=1 to Length(FileName)do Z[I-1]:=FileName[I];
  Z[Length(FileName)]:=#0;
  WinShellExecuteA(0,'open',@Z,NIL,NIL,SW_SHOWNORMAL);
 {$ELSE}
  {$IFDEF UNIX}
   Exec('/bin/sh','-c "xdg-open '''+FileName+''' >/dev/null 2>&1 &"');
  {$ELSE}
   WriteLn('Ouvrez le fichier ',FileName,' dans un navigateur Web.');
  {$ENDIF}
 {$ENDIF}
End;

{ -------------------------------------------------------------------
  Lecture d'un fichier de resultats JTL (CSV JMeter)
  ------------------------------------------------------------------- }

Var
 JtlF:Array[1..24] of String;
 JtlN:Integer;

Function ReadJtlRecord(Var F:Text):Boolean;
Var
 Chunk,Cur:String;
 I:Integer;
 InQ,QP:Boolean;
 C:Char;

 Procedure Push;
 Begin
  If JtlN<24 Then Begin
   Inc(JtlN);
   JtlF[JtlN]:=Cur;
  End;
  Cur:='';
 End;

Begin
 ReadJtlRecord:=False;
 JtlN:=0;
 If EOF(F)Then Exit;
 Cur:='';
 InQ:=False;
 QP:=False;
 Repeat
  Read(F,Chunk);
  For I:=1 to Length(Chunk)do Begin
   C:=Chunk[I];
   If QP Then Begin
    QP:=False;
    If C='"'Then Begin
     If Length(Cur)<255 Then Cur:=Cur+'"';
     Continue;
    End;
    InQ:=False;
   End;
   If InQ Then Begin
    If C='"'Then QP:=True
            Else If Length(Cur)<255 Then Cur:=Cur+C;
   End
    Else
   If C='"'Then InQ:=True Else
   If C=','Then Push
           Else If Length(Cur)<255 Then Cur:=Cur+C;
  End;
 Until Eoln(F)or EOF(F);
 ReadLn(F);
 Push;
 ReadJtlRecord:=True;
End;

Function LoadJtl(Const FileName:String):Boolean;
Var
 F:Text;
 ColTS,ColEl,ColLbl,ColCode,ColMsg,ColOk,ColFail,ColBytes,ColSent,ColAll,ColLat,ColCon,ColUrl:Integer;
 I,Pass:Integer;
 BaseSec,BaseMs,Sec,Ms,Rel,MaxEnd,Lines,Bad:LongInt;
 TS,Lbl:String;
 HaveBase,HasHeader,Ok,SaveJ,SaveL,SaveV:Boolean;
 Idx:Integer;
 Days,Rem:LongInt;

 Function Col(N:Integer):String;
 Begin
  If(N>0)and(N<=JtlN)Then Col:=JtlF[N]
                     Else Col:='';
 End;

 Function SplitTS(Const S:String;Var Sc,M:LongInt):Boolean;
 Var
  J:Integer;
 Begin
  SplitTS:=False;
  If(Length(S)<4)or(Length(S)>16)Then Exit;
  For J:=1 to Length(S)do If Not(S[J]in['0'..'9'])Then Exit;
  Sc:=StrToLong(Copy(S,1,Length(S)-3),0);
  M:=StrToLong(Copy(S,Length(S)-2,3),0);
  SplitTS:=True;
 End;

 Function EpochToStr(Sc:LongInt):String;
 Var
  Z,Era,Doe,Yoe,Y,Doy,Mp,D,M:LongInt;
 Begin
  Z:=Sc div 86400+719468;
  Rem:=Sc mod 86400;
  Era:=Z div 146097;
  Doe:=Z-Era*146097;
  Yoe:=(Doe-Doe div 1460+Doe div 36524-Doe div 146096)div 365;
  Y:=Yoe+Era*400;
  Doy:=Doe-(365*Yoe+Yoe div 4-Yoe div 100);
  Mp:=(5*Doy+2)div 153;
  D:=Doy-(153*Mp+2)div 5+1;
  If Mp<10 Then M:=Mp+3
           Else M:=Mp-9;
  If M<=2 Then Inc(Y);
  EpochToStr:=IStr(Y)+'-'+Pad0(M,2)+'-'+Pad0(D,2)+' '+Pad0(Rem div 3600,2)+':'+
              Pad0((Rem div 60)mod 60,2)+':'+Pad0(Rem mod 60,2)+' UTC';
 End;

Begin
 LoadJtl:=False;
 Assign(F,FileName);
 {$I-}Reset(F);{$I+}
 If IOResult<>0 Then Begin
  WriteLn('Impossible d''ouvrir le fichier de resultats ',FileName);
  Exit;
 End;
 ClearResults;
 ColTS:=1; ColEl:=2; ColLbl:=3; ColCode:=4; ColMsg:=5; ColOk:=8; ColFail:=9; ColBytes:=10;
 ColSent:=11; ColAll:=13; ColUrl:=14; ColLat:=15; ColCon:=17;
 HasHeader:=False;
 HaveBase:=False;
 BaseSec:=0;
 BaseMs:=0;
 MaxEnd:=0;
 Lines:=0;
 Bad:=0;
 SaveJ:=JtlOpen;
 SaveL:=LogOpen;
 SaveV:=Verbose;
 JtlOpen:=False;
 LogOpen:=False;
 Verbose:=False;
 For Pass:=1 to 2 do Begin
  If Pass=2 Then Begin
   Close(F);
   Reset(F);
  End;
  If ReadJtlRecord(F)Then Begin
   If JtlF[1]='timeStamp'Then Begin
    HasHeader:=True;
    ColTS:=0; ColEl:=0; ColLbl:=0; ColCode:=0; ColMsg:=0; ColOk:=0; ColFail:=0; ColBytes:=0;
    ColSent:=0; ColAll:=0; ColUrl:=0; ColLat:=0; ColCon:=0;
    For I:=1 to JtlN do Begin
     If JtlF[I]='timeStamp'Then ColTS:=I Else
     If JtlF[I]='elapsed'Then ColEl:=I Else
     If JtlF[I]='label'Then ColLbl:=I Else
     If JtlF[I]='responseCode'Then ColCode:=I Else
     If JtlF[I]='responseMessage'Then ColMsg:=I Else
     If JtlF[I]='success'Then ColOk:=I Else
     If JtlF[I]='failureMessage'Then ColFail:=I Else
     If JtlF[I]='bytes'Then ColBytes:=I Else
     If JtlF[I]='sentBytes'Then ColSent:=I Else
     If JtlF[I]='allThreads'Then ColAll:=I Else
     If JtlF[I]='URL'Then ColUrl:=I Else
     If JtlF[I]='Latency'Then ColLat:=I Else
     If JtlF[I]='Connect'Then ColCon:=I;
    End;
    If Not ReadJtlRecord(F)Then JtlN:=0;
   End;
  End;
  While JtlN>0 do Begin
   TS:=Col(ColTS);
   If SplitTS(TS,Sec,Ms)Then Begin
    If Pass=1 Then Begin
     If Not HaveBase or(Sec<BaseSec)or((Sec=BaseSec)and(Ms<BaseMs))Then Begin
      BaseSec:=Sec;
      BaseMs:=Ms;
      HaveBase:=True;
     End;
    End
     Else
    Begin
     Rel:=(Sec-BaseSec)*1000+(Ms-BaseMs);
     Lbl:=Col(ColLbl);
     Idx:=LabelFind(Lbl);
     If Idx=0 Then Idx:=LabelGet(Lbl,Pos('Number of samples in transaction',Col(ColMsg))=1);
     ActiveVU:=StrToLong(Col(ColAll),0);
     Ok:=LoStr(Col(ColOk))='true';
     RecordSample(NIL,Idx,Rel,StrToLong(Col(ColEl),0),StrToLong(Col(ColLat),0),
                  StrToLong(Col(ColCon),0),StrToLong(Col(ColBytes),0),StrToLong(Col(ColSent),0),
                  StrToLong(Col(ColCode),0),Col(ColCode),Col(ColMsg),Ok,Col(ColFail),Col(ColUrl));
     If Rel+StrToLong(Col(ColEl),0)>MaxEnd Then MaxEnd:=Rel+StrToLong(Col(ColEl),0);
     Inc(Lines);
    End;
   End
    Else
   If Pass=2 Then Inc(Bad);
   If Not ReadJtlRecord(F)Then JtlN:=0;
  End;
 End;
 Close(F);
 JtlOpen:=SaveJ;
 LogOpen:=SaveL;
 Verbose:=SaveV;
 ActiveVU:=0;
 If Lines=0 Then Begin
  WriteLn('Aucun echantillon lisible dans ',FileName,
          ' (format CSV JMeter avec horodatage en millisecondes attendu).');
  Exit;
 End;
 If Bad>0 Then WriteLn(Bad,' ligne(s) ignoree(s) dans ',FileName);
 EpochSec:=BaseSec;
 EpochMs:=BaseMs;
 StartDateStr:=EpochToStr(BaseSec);
 EndDateStr:=EpochToStr(BaseSec+(BaseMs+MaxEnd)div 1000);
 TestStartMs:=0;
 TestEndMs:=MaxEnd;
 If PlanName='Plan de test'Then PlanName:=FileName;
 ResultSource:='Resultats charges depuis '+FileName+' ('+IStr(Lines)+' echantillons)';
 HaveResults:=True;
 LoadJtl:=True;
End;

{ ====================================================================
  Ligne de commande, tests rapides et menu interactif
  ==================================================================== }

Var
 QThreads,QCount,QRampUp,QDuration,QThink,QTimeout:LongInt;
 QMethod:String[12];
 QData:String;
 QAssert,QContains:String;
 QHeaders:PItem;
 QTargets:PItem;      { Kind : 1 = URL, 2 = FILE, 3 = EXEC }
 QExecParams:String;
 VarOverrides:PItem;

Procedure ShowHelp;
Begin
 WriteLn('PMETER ',PMeterVersion,' : Outil de test de charge et de mesure de performances (style JMeter).');
 WriteLn;
 WriteLn('Syntaxe : PMETER /PLAN:plan.pmt|plan.jmx [options]');
 WriteLn('          PMETER /URL:adresse [/URL:adresse...] [/THREADS:n] [/COUNT:n] [options]');
 WriteLn('          PMETER /FILE:fichier /COUNT:nombre [/LOG:fichier]');
 WriteLn('          PMETER /EXEC:programme /COUNT:nombre [/LOG:fichier]');
 WriteLn('          PMETER /REPORT:resultats.jtl [/HTML:rapport.html] [/GRAPH]');
 WriteLn('          PMETER -n -t plan.jmx -l resultats.jtl -e -o rapport.html  (style JMeter)');
 {$IFDEF PMGUI}
 WriteLn('          PMETER [plan.pmt|plan.jmx]  (interface graphique, ou /GUI[:plan])');
 WriteLn('          PMETER /MENU              (menu interactif en mode texte)');
 {$ELSE}
 WriteLn('          PMETER                    (menu interactif)');
 WriteLn('          PMETER plan.pmt|plan.jmx  (execute le plan, comme /PLAN)');
 {$ENDIF}
 WriteLn;
 WriteLn('Plan et charge :');
 WriteLn(' /PLAN:fichier     Plan de test PMETER (.PMT) ou Apache JMeter (.JMX)');
 WriteLn(' /URL:adresse      Adresse HTTP ou HTTPS a tester (option repetable)');
 WriteLn(' /FILE:fichier     Ouverture repetee d''un fichier');
 WriteLn(' /EXEC:programme   Execution repetee d''un programme (/PARAMS:arguments)');
 WriteLn(' /THREADS:n        Nombre d''utilisateurs virtuels (unites concurrentes)');
 WriteLn(' /COUNT:n          Nombre d''iterations par unite (/LOOPS:n)');
 WriteLn(' /RAMPUP:s         Duree de la montee en charge en secondes');
 WriteLn(' /DURATION:s       Duree maximale du test en secondes');
 WriteLn(' /THINK:ms         Temps de reflexion apres chaque requete');
 WriteLn(' /METHOD:verbe     Methode HTTP (GET, POST, PUT, DELETE, HEAD, PATCH, OPTIONS)');
 WriteLn(' /DATA:corps       Corps de la requete HTTP');
 WriteLn(' /HEADER:"N: v"    En-tete HTTP supplementaire (option repetable)');
 WriteLn(' /ASSERT:codes     Codes de reponse attendus (ex. 200,2xx)');
 WriteLn(' /CONTAINS:texte   Texte attendu dans la reponse');
 WriteLn(' /TIMEOUT:ms       Delai de reponse maximal');
 WriteLn(' /PROXY:hote:port  Mandataire HTTP');
 WriteLn(' /VAR:nom=valeur   Definit ou remplace une variable ${nom}');
 WriteLn(' /NOKEEPALIVE      Desactive les connexions persistantes');
 WriteLn(' /SEED:n           Germe du generateur aleatoire');
 WriteLn;
 WriteLn('Resultats :');
 WriteLn(' /JTL:fichier      Resultats detailles au format CSV de JMeter');
 WriteLn(' /LOG:fichier      Journal texte des operations');
 WriteLn(' /HTML:fichier     Tableau de bord HTML avec graphiques');
 WriteLn(' /CSV:fichier      Rapport agrege au format CSV');
 WriteLn(' /GRAPH            Affiche les graphiques (fenetre Windows, VGA sous DOS, texte sinon)');
 WriteLn(' /OPEN             Ouvre le rapport HTML dans le navigateur');
 WriteLn(' /SUMMARY:s        Intervalle du resume periodique (0 = aucun, 5 par defaut)');
 WriteLn(' /VERBOSE          Affiche chaque echantillon');
 WriteLn(' /QUIET            Mode silencieux');
 WriteLn(' /NOCHART          Aucun graphique dans la console');
 WriteLn(' /MAXERROR:pct     Code de sortie 2 si le taux d''erreur depasse pct');
 WriteLn(' /MAXAVG:ms        Code de sortie 2 si le temps moyen depasse ms');
 WriteLn;
 WriteLn('Outils :');
 WriteLn(' /CHECK            Verifie et affiche le plan sans l''executer');
 WriteLn(' /SAVE:fichier     Enregistre le plan au format PMT');
 WriteLn(' /EXPORT:fichier   Exporte le plan au format Apache JMeter (.JMX)');
 WriteLn(' /SAMPLE:fichier   Ecrit un plan de test d''exemple commente');
 WriteLn(' /APDEX:t,f        Seuils APDEX en ms (500,1500 par defaut)');
End;

Procedure BuildQuickPlan;
Var
 P,H:PItem;
 S:PStep;
 G,Tmp:Integer;
 Lbl,Host,Path:String;
 Tls:Boolean;
 Port:Word;
Begin
 ClearPlan;
 G:=NewGroup('Utilisateurs');
 With Groups[G]^ do Begin
  Threads:=QThreads;
  RampUp:=QRampUp;
  If QDuration>0 Then Begin
   Duration:=QDuration;
   If QCount<=0 Then Loops:=-1
                Else Loops:=QCount;
  End
   Else
  If QCount>0 Then Loops:=QCount
              Else Loops:=1;
 End;
 P:=QTargets;
 Tmp:=0;
 While P<>NIL do Begin
  Inc(Tmp);
  Case P^.Kind of
   1:Begin
    S:=NewStep(skHttp);
    SetPStr(S^.Url,PS(P^.A));
    S^.Method:=QMethod;
    If QData<>''Then SetPStr(S^.Body,QData);
    H:=QHeaders;
    While H<>NIL do Begin
     AddItem(S^.Headers,ikHeader,PS(H^.A),'','','',0);
     H:=H^.Next;
    End;
    If QAssert<>''Then AddItem(S^.Asserts,akCodeIs,QAssert,'','','',0);
    If QContains<>''Then AddItem(S^.Asserts,akBodyContains,QContains,'','','',0);
    If ParseUrl(PS(P^.A),Tls,Host,Port,Path)Then Lbl:=QMethod+' '+Host+Path
                                          Else Lbl:=QMethod+' '+PS(P^.A);
    S^.Name:=Copy(Lbl,1,80);
    If PlanName='Plan de test'Then PlanName:='Test rapide de '+Copy(PS(P^.A),1,100);
   End;
   2:Begin
    S:=NewStep(skFile);
    SetPStr(S^.Url,PS(P^.A));
    SetPStr(S^.Expect,'OPEN');
    S^.Name:=Copy('Ouverture de '+PS(P^.A),1,80);
    PlanName:='Test d''ouverture de fichier';
   End;
   3:Begin
    S:=NewStep(skExec);
    SetPStr(S^.Url,PS(P^.A));
    SetPStr(S^.Params,QExecParams);
    S^.ExitCode:=-1;
    S^.Name:=Copy('Execution de '+PS(P^.A),1,80);
    PlanName:='Test d''execution de programme';
   End;
  End;
  If S<>NIL Then Begin
   S^.Think:=QThink;
   S^.Timeout:=QTimeout;
  End;
  P:=P^.Next;
 End;
 PlanLoaded:=Tmp>0;
End;

Procedure ApplyVarOverrides;
Var
 P:PItem;
Begin
 P:=VarOverrides;
 While P<>NIL do Begin
  SetGlobalVar(PS(P^.A),PS(P^.B));
  P:=P^.Next;
 End;
End;

Procedure CheckCriteria(Var Code:Integer);
Begin
 If Not HaveResults Then Exit;
 If(MaxErrPct>=0)and(StatErrPct(Total)>MaxErrPct)Then Begin
  WriteLn('ECHEC : taux d''erreur de ',RStr(StatErrPct(Total),2),'% superieur a ',RStr(MaxErrPct,2),'%');
  Code:=2;
 End;
 If(MaxAvgMs>=0)and(StatAvg(Total)>MaxAvgMs)Then Begin
  WriteLn('ECHEC : temps moyen de ',RStr(StatAvg(Total),0),' ms superieur a ',RStr(MaxAvgMs,0),' ms');
  Code:=2;
 End;
End;

Procedure ProduceOutputs;
Begin
 If Not HaveResults Then Exit;
 If HtmlName=''Then HtmlName:=ListenerFile(lkHtml);
 If Not Quiet Then ShowReport;
 If HtmlName<>''Then Begin
  If HtmlReport(HtmlName)Then Begin
   If Not Quiet Then WriteLn('Rapport HTML : ',HtmlName);
   If OpenReport Then OpenInBrowser(HtmlName);
  End;
 End;
 If CsvName<>''Then Begin
  If WriteAggregateCsv(CsvName)Then Begin
   If Not Quiet Then WriteLn('Rapport agrege CSV : ',CsvName);
  End
   Else
  WriteLn('Impossible de creer ',CsvName);
 End;
 If(JtlName<>'')and Not Quiet and(Pos('/REPORT',ResultSource)=0)and(Copy(ResultSource,1,9)<>'Resultats')Then
  WriteLn('Resultats JTL : ',JtlName);
 If ShowGraph Then ShowGraphs;
End;

{ -------------------------------------------------------------------
  Menu interactif
  ------------------------------------------------------------------- }

Function Ask(Const Prompt,Def:String):String;
Var
 S:String;
Begin
 If Def<>''Then Write(Prompt,' [',Def,'] : ')
           Else Write(Prompt,' : ');
 If EOF(Input)Then S:=''
              Else ReadLn(S);
 S:=Trim(S);
 If S=''Then S:=Def;
 Ask:=S;
End;

Procedure Wizard;
Var
 U:String;
Begin
 WriteLn;
 WriteLn('Assistant de test d''URL');
 WriteLn('------------------------');
 FreeItems(QTargets);
 FreeItems(QHeaders);
 U:=Ask('Adresse (URL) a tester','http://localhost/');
 AddItem(QTargets,1,U,'','','',0);
 QMethod:=UpStr(Ask('Methode HTTP','GET'));
 If IsBodyMethod(QMethod)Then QData:=Ask('Corps de la requete','')
                         Else QData:='';
 QThreads:=StrToLong(Ask('Nombre d''utilisateurs virtuels','10'),10);
 QRampUp:=StrToLong(Ask('Montee en charge (secondes)','5'),5);
 QDuration:=StrToLong(Ask('Duree maximale (secondes, 0 = selon les iterations)','0'),0);
 QCount:=StrToLong(Ask('Iterations par utilisateur','10'),10);
 QThink:=StrToLong(Ask('Temps de reflexion (ms)','0'),0);
 QAssert:=Ask('Codes de reponse attendus','2xx,3xx');
 QContains:=Ask('Texte attendu dans la reponse (facultatif)','');
 BuildQuickPlan;
 WriteLn;
 PrintPlan;
End;

Procedure Menu;
Var
 C,F:String;
Begin
 Repeat
  WriteLn;
  WriteLn('=================================================================');
  WriteLn(' PMETER ',PMeterVersion,' - Tests de charge et mesure de performances');
  WriteLn('=================================================================');
  If PlanLoaded Then WriteLn(' Plan courant : ',PlanName,' (',GroupCount,' groupe(s), ',StepCount,' element(s))')
                Else WriteLn(' Aucun plan charge');
  If HaveResults Then WriteLn(' Resultats : ',Total.Count,' echantillon(s), ',RStr(StatErrPct(Total),2),
                              '% d''erreurs');
  WriteLn;
  WriteLn('  1. Charger un plan de test (.PMT ou .JMX)');
  WriteLn('  2. Assistant de test d''URL');
  WriteLn('  3. Afficher le plan courant');
  WriteLn('  4. Executer le test');
  WriteLn('  5. Afficher le rapport agrege et les graphiques');
  WriteLn('  6. Afficher les graphiques');
  WriteLn('  7. Generer le tableau de bord HTML');
  WriteLn('  8. Charger des resultats JTL');
  WriteLn('  9. Enregistrer le plan (.PMT)');
  WriteLn('  E. Exporter le plan vers Apache JMeter (.JMX)');
  WriteLn('  X. Ecrire un plan d''exemple');
  WriteLn('  O. Options (fichiers de resultats, resume, mode detaille)');
  WriteLn('  Q. Quitter');
  WriteLn;
  C:=UpStr(Ask('Votre choix',''));
  If EOF(Input)and(C='')Then C:='Q';
  If C='1'Then Begin
   F:=Ask('Fichier du plan','');
   If(F<>'')and LoadPlan(F)Then Begin
    ApplyVarOverrides;
    PrintPlan;
   End;
  End
   Else
  If C='2'Then Wizard Else
  If C='3'Then Begin
   If PlanLoaded Then PrintPlan
                 Else WriteLn('Aucun plan charge.');
  End
   Else
  If C='4'Then Begin
   If RunTest Then ShowReport;
  End
   Else
  If C='5'Then ShowReport Else
  If C='6'Then ShowGraphs Else
  If C='7'Then Begin
   If HaveResults Then Begin
    F:=Ask('Fichier HTML','rapport.html');
    If HtmlReport(F)Then Begin
     WriteLn('Rapport ecrit dans ',F);
     If StrToBool(Ask('Ouvrir dans le navigateur (O/N)','N'),False)Then OpenInBrowser(F);
    End;
   End
    Else
   WriteLn('Aucun resultat disponible.');
  End
   Else
  If C='8'Then Begin
   F:=Ask('Fichier JTL','resultats.jtl');
   If LoadJtl(F)Then ShowReport;
  End
   Else
  If C='9'Then Begin
   If PlanLoaded Then Begin
    F:=Ask('Fichier PMT','plan.pmt');
    If SavePlanPMT(F)Then WriteLn('Plan enregistre dans ',F);
   End
    Else
   WriteLn('Aucun plan charge.');
  End
   Else
  If C='E'Then Begin
   If PlanLoaded Then Begin
    F:=Ask('Fichier JMX','plan.jmx');
    If ExportJMX(F)Then WriteLn('Plan exporte dans ',F);
   End
    Else
   WriteLn('Aucun plan charge.');
  End
   Else
  If C='X'Then Begin
   F:=Ask('Fichier','exemple.pmt');
   If WriteSamplePlan(F)Then WriteLn('Plan d''exemple ecrit dans ',F);
  End
   Else
  If C='O'Then Begin
   JtlName:=Ask('Fichier de resultats JTL (vide = aucun)',JtlName);
   LogName:=Ask('Journal texte (vide = aucun)',LogName);
   SummaryInterval:=StrToLong(Ask('Intervalle du resume periodique en secondes',IStr(SummaryInterval)),5);
   Verbose:=StrToBool(Ask('Afficher chaque echantillon (O/N)',BoolStr(Verbose)),False);
  End;
 Until(C='Q')or(C='0');
End;

{$IFDEF PMGUI}
{ ====================================================================
  Interface graphique : editeur arborescent de plans de test a la
  maniere de JMeter. Tout l'affichage (menus deroulants, menus
  contextuels, barre d'outils, arbre, panneau de proprietes, boites
  de dialogue, tableaux et graphiques) est dessine avec l'unite Graph
  de Pascal. Les entrees (clavier, souris) proviennent du BIOS sous
  DOS et des crochets de l'unite Graph sous Windows.
  ==================================================================== }

{$IFDEF WINDOWS}
Const
 WM_KEYDOWN_=$0100;
 WM_CHAR_=$0102;
 WM_LBUTTONDOWN_=$0201;
 WM_LBUTTONUP_=$0202;
 WM_LBUTTONDBLCLK_=$0203;
 WM_RBUTTONDOWN_=$0204;
 WM_RBUTTONUP_=$0205;
 WM_RBUTTONDBLCLK_=$0206;
 VK_SHIFT_=$10;
 VK_CONTROL_=$11;
 VK_LBUTTON_=$01;
 CF_TEXT_=1;
 GMEM_MOVEABLE_=$0002;

Function WinGetCursorPos(Var P:TWinPoint):LongBool;stdcall;external Dll_user32 name 'GetCursorPos';
Function WinScreenToClient(Wnd:TWinHandle;Var P:TWinPoint):LongBool;stdcall;
         external Dll_user32 name 'ScreenToClient';
Function WinGetKeyState(Key:LongInt):SmallInt;stdcall;external Dll_user32 name 'GetKeyState';
Function WinGetAsyncKeyState(Key:LongInt):SmallInt;stdcall;external Dll_user32 name 'GetAsyncKeyState';
Function WinIsWindow(Wnd:TWinHandle):LongBool;stdcall;external Dll_user32 name 'IsWindow';
Function WinOpenClipboard(Wnd:TWinHandle):LongBool;stdcall;external Dll_user32 name 'OpenClipboard';
Function WinCloseClipboard:LongBool;stdcall;external Dll_user32 name 'CloseClipboard';
Function WinEmptyClipboard:LongBool;stdcall;external Dll_user32 name 'EmptyClipboard';
Function WinSetClipboardData(Fmt:LongWord;Mem:TWinHandle):TWinHandle;stdcall;
         external Dll_user32 name 'SetClipboardData';
Function WinGetClipboardData(Fmt:LongWord):TWinHandle;stdcall;external Dll_user32 name 'GetClipboardData';
Function WinGlobalAlloc(Flags:LongWord;Size:PtrUInt):TWinHandle;stdcall;
         external Dll_kernel32 name 'GlobalAlloc';
Function WinGlobalLock(Mem:TWinHandle):Pointer;stdcall;external Dll_kernel32 name 'GlobalLock';
Function WinGlobalUnlock(Mem:TWinHandle):LongBool;stdcall;external Dll_kernel32 name 'GlobalUnlock';
Function WinGetConsoleWindow:TWinHandle;stdcall;external Dll_kernel32 name 'GetConsoleWindow';
Function WinGetConsoleProcessList(List:Pointer;Count:LongWord):LongWord;stdcall;
         external Dll_kernel32 name 'GetConsoleProcessList';
{$ENDIF}

{ -------------------------------------------------------------------
  Interface graphique : ecran, clavier, souris, presse-papiers
  ------------------------------------------------------------------- }

Const
  { Codes de touches de type BIOS (octet fort = code de balayage) }
 kbBack=8;
 kbTab=9;
 kbEnter=13;
 kbEsc=27;
 kbShiftTab=$0F00;
 kbUp=$4800;
 kbDown=$5000;
 kbLeft=$4B00;
 kbRight=$4D00;
 kbHome=$4700;
 kbEnd=$4F00;
 kbPgUp=$4900;
 kbPgDn=$5100;
 kbIns=$5200;
 kbDel=$5300;
 kbF1=$3B00;
 kbF2=$3C00;
 kbF3=$3D00;
 kbF4=$3E00;
 kbF5=$3F00;
 kbF6=$4000;
 kbF7=$4100;
 kbF8=$4200;
 kbF9=$4300;
 kbF10=$4400;
 kbF11=$8500;
 kbF12=$8600;
 kbCtrlUp=$8D00;
 kbCtrlDown=$9100;
 kbCtrlLeft=$7300;
 kbCtrlRight=$7400;
 kbCtrlHome=$7700;
 kbCtrlEnd=$7500;
 kbCtrlPgUp=$8400;
 kbCtrlPgDn=$7600;
 kbAltX=$2D00;
 kbClosed=$FFFF;      { Fenetre fermee }
 ssShift=1;
 ssCtrl=4;
  { Evenements }
 evNone=0;
 evKey=1;
 evDown=2;
 evUp=3;
 evMove=4;
  { Couleurs de l'interface (palette a 16 couleurs) }
 ucBlack=0;
 ucBlue=1;
 ucGreen=2;
 ucCyan=3;
 ucRed=4;
 ucMagenta=5;
 ucBrown=6;
 ucLight=7;
 ucDark=8;
 ucLBlue=9;
 ucLGreen=10;
 ucLCyan=11;
 ucLRed=12;
 ucLMagenta=13;
 ucYellow=14;
 ucWhite=15;
 GuRowH=14;           { Hauteur d'une ligne (menus, arbre, tableaux) }
 GuDblMs=450;         { Delai du double clic }

Type
 TGEvent=Record
  What:Byte;
  Key:Word;
  Shift:Byte;
  X,Y:Integer;
  Btn:Byte;           { 1 = bouton gauche, 2 = bouton droit }
  Dbl:Boolean;
 End;

Var
 GuW,GuH:Integer;
 GuMX,GuMY:Integer;
 GuBtn:Byte;
 GuDownT:Real;
 GuDownX,GuDownY:Integer;
 GuDownB:Byte;
 GuPaintLvl:Integer;
 GuClosed:Boolean;
 GuClip:PItem;        { Presse-papiers texte (une ligne par element) }
 {$IFDEF PMWINGUI}
 GuKQ:Array[0..63] of Word;
 GuKS:Array[0..63] of Byte;
 GuKHead,GuKTail:LongInt;
 GuMQW,GuMQB:Array[0..63] of Byte;
 GuMQX,GuMQY:Array[0..63] of SmallInt;
 GuMHead,GuMTail:LongInt;
 {$ENDIF}
 {$IFDEF PMDOSGUI}
 GuMouseOk:Boolean;
 GuDosBtn:Byte;
 {$ENDIF}
 {$IFDEF PMPTC}
 GuPtcBtn:Byte;
 {$ENDIF}

 { Conversion des accents : lettre suivie de ~ (aigu), ` (grave),
   ^ (circonflexe) ou c% (cedille) vers la page de codes 437 de la
   police de l'unite Graph. Le source reste ainsi en ASCII. }
Function Fr(Const S:String):String;
Var
 I:Integer;
 R:String;
 C,M,T:Char;
Begin
 R:='';
 I:=1;
 While I<=Length(S)do Begin
  C:=S[I];
  If I<Length(S)Then M:=S[I+1]
                Else M:=#0;
  T:=#0;
  Case M of
   '~':Case C of
    'e':T:=#130;
    'E':T:=#144;
    'a':T:=#160;
    'i':T:=#161;
    'o':T:=#162;
    'u':T:=#163;
   End;
   '`':Case C of
    'e':T:=#138;
    'a':T:=#133;
    'u':T:=#151;
    'A','E':T:=C;
   End;
   '^':Case C of
    'e':T:=#136;
    'a':T:=#131;
    'i':T:=#140;
    'o':T:=#147;
    'u':T:=#150;
    'E':T:='E';
   End;
   '%':Case C of
    'c':T:=#135;
    'C':T:=#128;
   End;
  End;
  If T<>#0 Then Begin
   R:=R+T;
   Inc(I,2);
  End
   Else
  Begin
   R:=R+C;
   Inc(I);
  End;
 End;
 Fr:=R;
End;

{ --- Primitives de dessin ------------------------------------------- }

Procedure GuBegin;
{$IFDEF PMDOSGUI}
Var
 R:Registers;
{$ENDIF}
Begin
 Inc(GuPaintLvl);
 {$IFDEF PMDOSGUI}
 If(GuPaintLvl=1)and GuMouseOk Then Begin
  R.AX:=2;
  Intr($33,R);
 End;
 {$ENDIF}
End;

Procedure GuEnd;
{$IFDEF PMDOSGUI}
Var
 R:Registers;
{$ENDIF}
Begin
 If GuPaintLvl>0 Then Dec(GuPaintLvl);
 If GuPaintLvl=0 Then Begin
  {$IFDEF PMDOSGUI}
  If GuMouseOk Then Begin
   R.AX:=1;
   Intr($33,R);
  End;
  {$ENDIF}
  {$IFDEF PMWINGUI}
  WinInvalidateRect(GraphWindow,NIL,False);
  {$ENDIF}
 End;
End;

Procedure GuBar(X1,Y1,X2,Y2:Integer;C:Byte);
Begin
 If(X2<X1)or(Y2<Y1)Then Exit;
 SetFillStyle(SolidFill,C);
 Bar(X1,Y1,X2,Y2);
End;

Procedure GuRect(X1,Y1,X2,Y2:Integer;C:Byte);
Begin
 SetColor(C);
 Rectangle(X1,Y1,X2,Y2);
End;

Procedure GuLine(X1,Y1,X2,Y2:Integer;C:Byte);
Begin
 SetColor(C);
 Line(X1,Y1,X2,Y2);
End;

Procedure GuText(X,Y:Integer;Const S:String;C:Byte);
Begin
 SetColor(C);
 OutTextXY(X,Y,S);
End;

 { Tronque une chaine pour qu'elle tienne dans W pixels }
Function GuFit(Const S:String;W:Integer):String;
Var
 N:Integer;
Begin
 N:=W div 8;
 If N<=0 Then GuFit:='' Else
 If Length(S)<=N Then GuFit:=S Else
 If N<=2 Then GuFit:=Copy(S,1,N)
         Else GuFit:=Copy(S,1,N-1)+#175;
End;

Procedure GuTextFit(X,Y,W:Integer;Const S:String;C:Byte);
Begin
 GuText(X,Y,GuFit(S,W),C);
End;

 { Relief : Up = en saillie, sinon en creux }
Procedure GuBevel(X1,Y1,X2,Y2:Integer;Up:Boolean);
Var
 A,B:Byte;
Begin
 If Up Then Begin
  A:=ucWhite;
  B:=ucDark;
 End
  Else
 Begin
  A:=ucDark;
  B:=ucWhite;
 End;
 GuLine(X1,Y1,X2,Y1,A);
 GuLine(X1,Y1,X1,Y2,A);
 GuLine(X2,Y1,X2,Y2,B);
 GuLine(X1,Y2,X2,Y2,B);
End;

Procedure GuButton(X1,Y1,X2,Y2:Integer;Const Caption:String;Pressed,Enabled:Boolean);
Var
 C:Byte;
 TX,TY:Integer;
Begin
 GuBar(X1,Y1,X2,Y2,ucLight);
 GuRect(X1,Y1,X2,Y2,ucDark);
 GuBevel(X1+1,Y1+1,X2-1,Y2-1,Not Pressed);
 If Enabled Then C:=ucBlack
            Else C:=ucDark;
 TX:=(X1+X2)div 2-Length(Caption)*4;
 TY:=(Y1+Y2)div 2-3;
 If Pressed Then Begin
  Inc(TX);
  Inc(TY);
 End;
 If Not Enabled Then GuText(TX+1,TY+1,Caption,ucWhite);
 GuText(TX,TY,Caption,C);
End;

 { Zone de saisie en creux }
Procedure GuField(X1,Y1,X2,Y2:Integer;Bg:Byte);
Begin
 GuBar(X1,Y1,X2,Y2,Bg);
 GuBevel(X1-1,Y1-1,X2+1,Y2+1,False);
End;

Procedure GuCheckBox(X,Y:Integer;Checked,Enabled:Boolean);
Var
 C:Byte;
Begin
 If Enabled Then GuField(X,Y,X+9,Y+9,ucWhite)
            Else GuField(X,Y,X+9,Y+9,ucLight);
 If Checked Then Begin
  If Enabled Then C:=ucBlack
             Else C:=ucDark;
  GuLine(X+2,Y+4,X+4,Y+7,C);
  GuLine(X+2,Y+5,X+4,Y+8,C);
  GuLine(X+4,Y+7,X+8,Y+2,C);
  GuLine(X+4,Y+8,X+8,Y+3,C);
 End;
End;

 { Petit triangle : Dir 0 = bas, 1 = haut, 2 = droite, 3 = gauche }
Procedure GuArrow(CX,CY:Integer;Dir:Byte;C:Byte);
Var
 I:Integer;
Begin
 For I:=0 to 3 do Case Dir of
  0:GuLine(CX-3+I,CY-1+I,CX+3-I,CY-1+I,C);
  1:GuLine(CX-3+I,CY+2-I,CX+3-I,CY+2-I,C);
  2:GuLine(CX-1+I,CY-3+I,CX-1+I,CY+3-I,C);
  3:GuLine(CX+2-I,CY-3+I,CX+2-I,CY+3-I,C);
 End;
End;

 { Barre de defilement verticale }
Procedure GuScrollBar(X1,Y1,X2,Y2:Integer;Pos,Page,Total:LongInt);
Var
 H,T1,T2:LongInt;
Begin
 GuBar(X1,Y1,X2,Y2,ucLight);
 GuButton(X1,Y1,X2,Y1+X2-X1,'',False,True);
 GuArrow((X1+X2)div 2,Y1+(X2-X1)div 2,1,ucBlack);
 GuButton(X1,Y2-(X2-X1),X2,Y2,'',False,True);
 GuArrow((X1+X2)div 2,Y2-(X2-X1)div 2,0,ucBlack);
 H:=(Y2-Y1)-2*(X2-X1)-2;
 If(Total>Page)and(H>8)Then Begin
  T1:=Y1+(X2-X1)+1+H*Pos div Total;
  T2:=T1+MaxL(8,H*Page div Total);
  If T2>Y2-(X2-X1)-1 Then T2:=Y2-(X2-X1)-1;
  GuButton(X1,T1,X2,T2,'',False,True);
 End;
End;

 { Zone touchee dans une barre de defilement : 1 = fleche haut,
   2 = page precedente, 3 = curseur, 4 = page suivante, 5 = fleche bas }
Function GuScrollHit(X1,Y1,X2,Y2,Y:Integer;Pos,Page,Total:LongInt):Integer;
Var
 H,T1,T2:LongInt;
Begin
 If Y<=Y1+(X2-X1)Then GuScrollHit:=1 Else
 If Y>=Y2-(X2-X1)Then GuScrollHit:=5
  Else
 Begin
  H:=(Y2-Y1)-2*(X2-X1)-2;
  If(Total<=Page)or(H<=8)Then Begin
   GuScrollHit:=0;
   Exit;
  End;
  T1:=Y1+(X2-X1)+1+H*Pos div Total;
  T2:=T1+MaxL(8,H*Page div Total);
  If Y<T1 Then GuScrollHit:=2 Else
  If Y>T2 Then GuScrollHit:=4
          Else GuScrollHit:=3;
 End;
End;

 { Position de defilement correspondant a l'ordonnee Y du curseur }
Function GuScrollPos(Y1,Y2,BW,Y:Integer;Page,Total:LongInt):LongInt;
Var
 H,P:LongInt;
Begin
 H:=(Y2-Y1)-2*BW-2;
 If H<=0 Then P:=0
         Else P:=LongInt(Y-Y1-BW)*Total div H-Page div 2;
 If P>Total-Page Then P:=Total-Page;
 If P<0 Then P:=0;
 GuScrollPos:=P;
End;

Function GuIn(X,Y,X1,Y1,X2,Y2:Integer):Boolean;
Begin
 GuIn:=(X>=X1)and(X<=X2)and(Y>=Y1)and(Y<=Y2);
End;

{ --- Clavier et souris ---------------------------------------------- }

{$IFDEF PMWINGUI}
 { Crochets de l'unite Graph (appeles dans le fil de la fenetre) }
Function GuWinKey(Wnd:TWinHandle;Msg:LongWord;WP:PtrUInt;LP:PtrInt):PtrInt;stdcall;
Var
 K:Word;
 Sh:Byte;
Begin
 GuWinKey:=0;
 K:=0;
 Sh:=0;
 If WinGetKeyState(VK_SHIFT_)<0 Then Sh:=ssShift;
 If WinGetKeyState(VK_CONTROL_)<0 Then Sh:=Sh or ssCtrl;
 If Msg=WM_CHAR_ Then Begin
  K:=WP and $FF;
  If(K=9)and((Sh and ssShift)<>0)Then K:=kbShiftTab;
 End
  Else
 If Msg=WM_KEYDOWN_ Then Begin
  Case WP of
   $21:K:=kbPgUp;
   $22:K:=kbPgDn;
   $23:K:=kbEnd;
   $24:K:=kbHome;
   $25:K:=kbLeft;
   $26:K:=kbUp;
   $27:K:=kbRight;
   $28:K:=kbDown;
   $2D:K:=kbIns;
   $2E:K:=kbDel;
   $70..$79:K:=($3B+WP-$70)shl 8;
   $7A:K:=kbF11;
   $7B:K:=kbF12;
  End;
  If(Sh and ssCtrl)<>0 Then Case K of
   kbUp:K:=kbCtrlUp;
   kbDown:K:=kbCtrlDown;
   kbLeft:K:=kbCtrlLeft;
   kbRight:K:=kbCtrlRight;
   kbHome:K:=kbCtrlHome;
   kbEnd:K:=kbCtrlEnd;
   kbPgUp:K:=kbCtrlPgUp;
   kbPgDn:K:=kbCtrlPgDn;
  End;
 End;
 If(K<>0)and(((GuKHead+1)and 63)<>GuKTail)Then Begin
  GuKQ[GuKHead]:=K;
  GuKS[GuKHead]:=Sh;
  GuKHead:=(GuKHead+1)and 63;
 End;
End;

Function GuWinMouse(Wnd:TWinHandle;Msg:LongWord;WP:PtrUInt;LP:PtrInt):PtrInt;stdcall;
Var
 W,B:Byte;
Begin
 GuWinMouse:=0;
 W:=0;
 B:=0;
 Case Msg of
  WM_LBUTTONDOWN_,WM_LBUTTONDBLCLK_:Begin
   W:=evDown;
   B:=1;
  End;
  WM_RBUTTONDOWN_,WM_RBUTTONDBLCLK_:Begin
   W:=evDown;
   B:=2;
  End;
  WM_LBUTTONUP_:Begin
   W:=evUp;
   B:=1;
  End;
  WM_RBUTTONUP_:Begin
   W:=evUp;
   B:=2;
  End;
 End;
 If(W<>0)and(((GuMHead+1)and 63)<>GuMTail)Then Begin
  GuMQW[GuMHead]:=W;
  GuMQB[GuMHead]:=B;
  GuMQX[GuMHead]:=SmallInt(LP and $FFFF);
  GuMQY[GuMHead]:=SmallInt((LP shr 16)and $FFFF);
  GuMHead:=(GuMHead+1)and 63;
 End;
End;
{$ENDIF}

Function GuShiftNow:Byte;
Var
 Sh:Byte;
 {$IFDEF PMDOSGUI}
 R:Registers;
 {$ENDIF}
Begin
 Sh:=0;
 {$IFDEF PMWINGUI}
 If WinGetAsyncKeyState(VK_SHIFT_)<0 Then Sh:=ssShift;
 If WinGetAsyncKeyState(VK_CONTROL_)<0 Then Sh:=Sh or ssCtrl;
 {$ENDIF}
 {$IFDEF PMDOSGUI}
 R.AH:=2;
 Intr($16,R);
 If(R.AL and 3)<>0 Then Sh:=ssShift;
 If(R.AL and 4)<>0 Then Sh:=Sh or ssCtrl;
 {$ENDIF}
 GuShiftNow:=Sh;
End;

 { Lecture non bloquante d'un evenement brut }
Function GuPollRaw(Var E:TGEvent):Boolean;
Var
 X,Y:Integer;
 B:Byte;
 {$IFDEF PMWINGUI}
 P:TWinPoint;
 {$ENDIF}
 {$IFDEF PMDOSGUI}
 R:Registers;
 K:Word;
 {$ENDIF}
 {$IFDEF PMPTC}
 LX,LY,LB:LongInt;
 C:Char;
 {$ENDIF}
Begin
 GuPollRaw:=True;
 FillChar(E,SizeOf(E),0);
 E.X:=GuMX;
 E.Y:=GuMY;
 {$IFDEF PMWINGUI}
 If GuKTail<>GuKHead Then Begin
  E.What:=evKey;
  E.Key:=GuKQ[GuKTail];
  E.Shift:=GuKS[GuKTail];
  GuKTail:=(GuKTail+1)and 63;
  Exit;
 End;
 While GuMTail<>GuMHead do Begin
  E.What:=GuMQW[GuMTail];
  E.Btn:=GuMQB[GuMTail];
  E.X:=GuMQX[GuMTail];
  E.Y:=GuMQY[GuMTail];
  GuMTail:=(GuMTail+1)and 63;
  If(E.What=evUp)and((GuBtn and E.Btn)=0)Then Continue;
  If E.What=evDown Then GuBtn:=GuBtn or E.Btn
                   Else GuBtn:=GuBtn and Not E.Btn;
  GuMX:=E.X;
  GuMY:=E.Y;
  E.Shift:=GuShiftNow;
  Exit;
 End;
 If((GuBtn and 1)<>0)and(WinGetAsyncKeyState(VK_LBUTTON_)>=0)and
   (WinGetAsyncKeyState(2)>=0)Then Begin
  E.What:=evUp;
  E.Btn:=1;
  GuBtn:=GuBtn and Not 1;
  Exit;
 End;
 If Not WinIsWindow(GraphWindow)Then Begin
  GuClosed:=True;
  E.What:=evKey;
  E.Key:=kbClosed;
  Exit;
 End;
 If WinGetCursorPos(P)Then Begin
  WinScreenToClient(GraphWindow,P);
  X:=P.X;
  Y:=P.Y;
  If(X<>GuMX)or(Y<>GuMY)Then Begin
   GuMX:=X;
   GuMY:=Y;
   E.What:=evMove;
   E.X:=X;
   E.Y:=Y;
   Exit;
  End;
 End;
 {$ENDIF}
 {$IFDEF PMDOSGUI}
 R.AH:=$11;
 Intr($16,R);
 If(R.Flags and FZero)=0 Then Begin
  R.AH:=$10;
  Intr($16,R);
  K:=R.AX;
  If(Lo(K)<>0)and(Lo(K)<>$E0)Then K:=Lo(K)
                             Else K:=K and $FF00;
  E.What:=evKey;
  E.Key:=K;
  E.Shift:=GuShiftNow;
  Exit;
 End;
 If GuMouseOk Then Begin
  R.AX:=3;
  Intr($33,R);
  X:=R.CX;
  Y:=R.DX;
  B:=R.BL and 3;
  If B<>GuDosBtn Then Begin
   If((B and 1)<>0)<>((GuDosBtn and 1)<>0)Then E.Btn:=1
                                          Else E.Btn:=2;
   If(B and E.Btn)<>0 Then E.What:=evDown
                      Else E.What:=evUp;
   GuDosBtn:=GuDosBtn xor E.Btn;
   GuBtn:=GuDosBtn;
   GuMX:=X;
   GuMY:=Y;
   E.X:=X;
   E.Y:=Y;
   E.Shift:=GuShiftNow;
   Exit;
  End;
  If(X<>GuMX)or(Y<>GuMY)Then Begin
   GuMX:=X;
   GuMY:=Y;
   E.What:=evMove;
   E.X:=X;
   E.Y:=Y;
   Exit;
  End;
 End;
 {$ENDIF}
 {$IFDEF PMPTC}
 If KeyPressed Then Begin
  C:=ReadKey;
  If C=#0 Then E.Key:=Ord(ReadKey)shl 8
          Else E.Key:=Ord(C);
  E.What:=evKey;
  Exit;
 End;
 GetMouseState(LX,LY,LB);
 X:=LX;
 Y:=LY;
 B:=LB and 3;
 If B<>GuPtcBtn Then Begin
  If((B and 1)<>0)<>((GuPtcBtn and 1)<>0)Then E.Btn:=1
                                         Else E.Btn:=2;
  If(B and E.Btn)<>0 Then E.What:=evDown
                     Else E.What:=evUp;
  GuPtcBtn:=GuPtcBtn xor E.Btn;
  GuBtn:=GuPtcBtn;
  GuMX:=X;
  GuMY:=Y;
  E.X:=X;
  E.Y:=Y;
  Exit;
 End;
 If(X<>GuMX)or(Y<>GuMY)Then Begin
  GuMX:=X;
  GuMY:=Y;
  E.What:=evMove;
  E.X:=X;
  E.Y:=Y;
  Exit;
 End;
 {$ENDIF}
 GuPollRaw:=False;
End;

 { Lecture non bloquante avec detection du double clic }
Function GuPoll(Var E:TGEvent):Boolean;
Begin
 If Not GuPollRaw(E)Then Begin
  GuPoll:=False;
  Exit;
 End;
 GuPoll:=True;
 If E.What=evDown Then Begin
  If(E.Btn=GuDownB)and(NowMs-GuDownT<GuDblMs)and(Abs(E.X-GuDownX)<5)and(Abs(E.Y-GuDownY)<5)Then Begin
   E.Dbl:=True;
   GuDownT:=-1E9;
  End
   Else
  Begin
   GuDownT:=NowMs;
   GuDownX:=E.X;
   GuDownY:=E.Y;
   GuDownB:=E.Btn;
  End;
 End;
End;

 { Attente bloquante d'un evenement }
Procedure GuWait(Var E:TGEvent);
Begin
 While Not GuPoll(E)do SleepMs(10);
End;

{ --- Presse-papiers texte ------------------------------------------- }

Procedure ClipSetLines(L:PItem);
{$IFDEF PMWINGUI}
Var
 P:PItem;
 N,I:LongInt;
 H:TWinHandle;
 Q:PChar;
 S:String;
{$ENDIF}
Begin
 If L<>GuClip Then Begin
  FreeItems(GuClip);
  While L<>NIL do Begin
   AddItem(GuClip,0,PS(L^.A),'','','',0);
   L:=L^.Next;
  End;
 End;
 {$IFDEF PMWINGUI}
 N:=1;
 P:=GuClip;
 While P<>NIL do Begin
  Inc(N,Length(PS(P^.A))+2);
  P:=P^.Next;
 End;
 If WinOpenClipboard(0)Then Begin
  WinEmptyClipboard;
  H:=WinGlobalAlloc(GMEM_MOVEABLE_,N);
  If H<>0 Then Begin
   Q:=WinGlobalLock(H);
   P:=GuClip;
   While P<>NIL do Begin
    S:=PS(P^.A);
    For I:=1 to Length(S)do Begin
     Q^:=S[I];
     Inc(Q);
    End;
    If P^.Next<>NIL Then Begin
     Q^:=#13;
     Inc(Q);
     Q^:=#10;
     Inc(Q);
    End;
    P:=P^.Next;
   End;
   Q^:=#0;
   WinGlobalUnlock(H);
   WinSetClipboardData(CF_TEXT_,H);
  End;
  WinCloseClipboard;
 End;
 {$ENDIF}
End;

Procedure ClipSetStr(Const S:String);
Var
 L:PItem;
Begin
 L:=NIL;
 AddItem(L,0,S,'','','',0);
 ClipSetLines(L);
 FreeItems(L);
End;

 { Relit le presse-papiers du systeme (Windows) }
Procedure ClipRefresh;
{$IFDEF PMWINGUI}
Var
 H:TWinHandle;
 Q:PChar;
 S:String;
{$ENDIF}
Begin
 {$IFDEF PMWINGUI}
 If WinOpenClipboard(0)Then Begin
  H:=WinGetClipboardData(CF_TEXT_);
  If H<>0 Then Begin
   Q:=WinGlobalLock(H);
   If Q<>NIL Then Begin
    FreeItems(GuClip);
    S:='';
    While Q^<>#0 do Begin
     If Q^=#10 Then Begin
      AddItem(GuClip,0,S,'','','',0);
      S:='';
     End
      Else
     If(Q^<>#13)and(Length(S)<255)Then Begin
      If Q^=#9 Then S:=S+' '
               Else S:=S+Q^;
     End;
     Inc(Q);
    End;
    If S<>''Then AddItem(GuClip,0,S,'','','',0);
    WinGlobalUnlock(H);
   End;
  End;
  WinCloseClipboard;
 End;
 {$ENDIF}
End;

Function ClipStr:String;
Begin
 ClipRefresh;
 If GuClip=NIL Then ClipStr:=''
               Else ClipStr:=PS(GuClip^.A);
End;

{ --- Ouverture et fermeture du mode graphique ---------------------- }

Function GuOpen:Boolean;
Var
 Gd,Gm:Integer;
 Path:String;
 {$IFDEF PMDOSGUI}
 R:Registers;
 I:Integer;
 {$ENDIF}
Begin
 GuOpen:=False;
 Path:='';
 {$IFDEF PMWINGUI}
 Gd:=VESA;
 Gm:=mMaximizedWindow16;
 WindowTitle:='PMETER - Tests de charge';
 {$ENDIF}
 {$IFDEF PMPTC}
 Gd:=VESA;
 If GetEnv('PMETER_VGA')<>''Then Gm:=m640x480x16
                            Else Gm:=m800x600x16;
 {$ENDIF}
 {$IFDEF PMDOSGUI}
 Gd:=VGA;
 Gm:=VGAHi;
 Path:=ParamStr(0);
 I:=Length(Path);
 While(I>0)and Not(Path[I]in['\',':'])do Dec(I);
 Path:=Copy(Path,1,I);
 {$ENDIF}
 InitGraph(Gd,Gm,Path);
 If GraphResult<>grOk Then Begin
  Gd:=Detect;
  InitGraph(Gd,Gm,Path);
  If GraphResult<>grOk Then Exit;
 End;
 GuW:=GetMaxX+1;
 GuH:=GetMaxY+1;
 SetTextStyle(DefaultFont,HorizDir,1);
 SetTextJustify(LeftText,TopText);
 SetLineStyle(SolidLn,0,NormWidth);
 GuPaintLvl:=0;
 GuBtn:=0;
 GuDownT:=-1E9;
 GuDownB:=0;
 GuMX:=-1;
 GuMY:=-1;
 GuClosed:=False;
 {$IFDEF PMWINGUI}
 GuKHead:=0;
 GuKTail:=0;
 GuMHead:=0;
 GuMTail:=0;
 DrawToScreen:=False;
 Pointer(CharMessageHandler):=@GuWinKey;
 Pointer(MouseMessageHandler):=@GuWinMouse;
 {$ENDIF}
 {$IFDEF PMDOSGUI}
 R.AX:=0;
 Intr($33,R);
 GuMouseOk:=R.AX=$FFFF;
 GuDosBtn:=0;
 If GuMouseOk Then Begin
  R.AX:=7;
  R.CX:=0;
  R.DX:=GuW-1;
  Intr($33,R);
  R.AX:=8;
  R.CX:=0;
  R.DX:=GuH-1;
  Intr($33,R);
  R.AX:=1;
  Intr($33,R);
 End;
 {$ENDIF}
 {$IFDEF PMPTC}
 InitMouse;
 GuPtcBtn:=0;
 {$ENDIF}
 GuOpen:=True;
End;

Procedure GuCloseGraph;
{$IFDEF PMDOSGUI}
Var
 R:Registers;
{$ENDIF}
Begin
 {$IFDEF PMDOSGUI}
 If GuMouseOk Then Begin
  R.AX:=2;
  Intr($33,R);
 End;
 {$ENDIF}
 {$IFDEF PMWINGUI}
 CharMessageHandler:=NIL;
 MouseMessageHandler:=NIL;
 {$ENDIF}
 CloseGraph;
End;

{ -------------------------------------------------------------------
  Interface graphique : arbre du plan de test (modele d'edition)
  Chaque noeud correspond a un element de JMeter et conserve ses
  proprietes sous la forme de paires CLE=valeur du format PMT. Le
  plan execute est produit en ecrivant l'arbre au format PMT, puis
  en le relisant avec LoadPlanPMT.
  ------------------------------------------------------------------- }

Const
 nkPlan=1;
 nkGroup=2;
 nkHttp=10;
 nkTcp=11;
 nkFile=12;
 nkExec=13;
 nkDns=14;
 nkPause=15;
 nkTx=20;
 nkOnce=21;
 nkIf=22;
 nkLoop=23;
 nkWhile=24;
 nkSimple=25;
 nkHeaders=30;
 nkCookies=31;
 nkDefaults=32;
 nkVars=33;
 nkCsv=34;
 nkTimer=40;
 nkTput=41;
 nkAssert=50;
 nkExtract=51;
 nkListener=60;
 nkDialog=99;

 MaxTpl=39;
 TplKind:Array[1..MaxTpl] of Byte=(
  nkGroup,nkHttp,nkTcp,nkDns,nkFile,nkExec,nkPause,
  nkTx,nkSimple,nkLoop,nkIf,nkWhile,nkOnce,
  nkHeaders,nkCookies,nkDefaults,nkVars,nkCsv,
  nkTimer,nkTimer,nkTimer,nkTput,
  nkAssert,nkAssert,nkAssert,nkAssert,nkAssert,nkAssert,nkAssert,
  nkExtract,nkExtract,nkExtract,nkExtract,
  nkListener,nkListener,nkListener,nkListener,nkListener,nkListener);
 TplText:Array[1..MaxTpl] of String[44]=(
  'Groupe d''unite~s (Thread Group)','Reque^te HTTP','Reque^te TCP','Re~solution DNS',
  'Acce`s fichier','Exe~cution de programme','Pause (Flow Control Action)',
  'Contro^leur de transaction','Contro^leur simple','Contro^leur de boucle',
  'Contro^leur Si (If)','Contro^leur Tant que (While)','Contro^leur Une seule fois',
  'Gestionnaire d''en-te^tes HTTP','Gestionnaire de te~moins (cookies)',
  'Valeurs HTTP par de~faut','Variables de~finies par l''utilisateur','Source de donne~es CSV',
  'Minuterie constante','Minuterie ale~atoire uniforme','Minuterie ale~atoire gaussienne',
  'Minuterie de de~bit constant',
  'Assertion de re~ponse (contient)','Assertion de re~ponse (ne contient pas)',
  'Assertion de re~ponse (e~gale)','Assertion de code de re~ponse','Assertion d''en-te^te',
  'Assertion de dure~e','Assertion de taille',
  'Extracteur par bornes','Extracteur d''expression re~gulie`re','Extracteur JSON',
  'Extracteur d''en-te^te',
  'Rapport de synthe`se','Rapport agre~ge~','Arbre de re~sultats','Graphique de re~sultats',
  'E~criture des re~sultats (JTL)','Tableau de bord HTML');
 TplProps:Array[1..MaxTpl] of String[90]=(
  'NAME=Groupe d''unites|THREADS=1|RAMPUP=1|LOOPS=1',
  'NAME=Requete HTTP|METHOD=GET|URL=http://localhost/',
  'NAME=Requete TCP|HOST=localhost:80|SEND=GET / HTTP/1.0\r\n\r\n',
  'NAME=Resolution DNS|HOST=localhost',
  'NAME=Fichier|PATH=donnees.txt|MODE=READ',
  'NAME=Execution|PROGRAM=|EXITCODE=0',
  'NAME=Pause|DURATION=1000',
  'NAME=Transaction','NAME=Controleur simple','NAME=Controleur de boucle|COUNT=2',
  'NAME=Controleur Si|CONDITION=${variable}==valeur',
  'NAME=Controleur Tant que|CONDITION=${continuer}!=non',
  'NAME=Une seule fois',
  'HEADER=Accept: */*','',
  'BASEURL=http://localhost|TIMEOUT=30000|CONNECTTIMEOUT=10000',
  'VAR=hote=localhost',
  'FILE=donnees.csv|VARS=utilisateur,motdepasse|DELIMITER=,|RECYCLE=true|STOPTHREAD=false',
  'TIMER=CONSTANT|TIMERDELAY=300|TIMERRANGE=0',
  'TIMER=UNIFORM|TIMERDELAY=100|TIMERRANGE=500',
  'TIMER=GAUSSIAN|TIMERDELAY=300|TIMERRANGE=100',
  'THROUGHPUT=60',
  'TYPE=CONTAINS|VALUE=texte','TYPE=NOTCONTAINS|VALUE=erreur','TYPE=EQUALS|VALUE=OK',
  'TYPE=CODE|VALUE=200','TYPE=HEADER|VALUE=Content-Type','TYPE=DURATION|VALUE=1000',
  'TYPE=MINSIZE|VALUE=100',
  'TYPE=BOUNDARY|VAR=titre|LEFT=<title>|RIGHT=</title>|MATCH=1',
  'TYPE=REGEX|VAR=valeur|REGEX=name="(.+?)"|MATCH=1',
  'TYPE=JSON|VAR=jeton|PATH=$.token',
  'TYPE=HEADER|VAR=session|HEADER=Set-Cookie',
  'NAME=Rapport de synthese|TYPE=SUMMARY','NAME=Rapport agrege|TYPE=AGGREGATE',
  'NAME=Arbre de resultats|TYPE=TREE','NAME=Graphique de resultats|TYPE=GRAPH',
  'NAME=Ecriture des resultats|TYPE=WRITER|FILE=resultats.jtl',
  'NAME=Tableau de bord HTML|TYPE=HTML|FILE=rapport.html');

Type
 PGNode=^TGNode;
 TGNode=Record
  Kind:Byte;
  Off:Boolean;       { Element desactive }
  Open:Boolean;      { Deplie dans l'arbre }
  Mark:Boolean;      { Trouve par la recherche }
  Props:PItem;       { A = cle, B = valeur, Off = ligne desactivee }
  Parent,First,Next:PGNode;
 End;

Var
 GRoot:PGNode;

Function GIsSampler(K:Byte):Boolean;
Begin
 GIsSampler:=(K>=nkHttp)and(K<=nkPause);
End;

Function GIsCtl(K:Byte):Boolean;
Begin
 GIsCtl:=(K>=nkTx)and(K<=nkSimple);
End;

Function GIsStep(K:Byte):Boolean;
Begin
 GIsStep:=GIsSampler(K)or GIsCtl(K);
End;

Function GIsItem(K:Byte):Boolean;
Begin
 GIsItem:=K in[nkHeaders,nkCookies,nkDefaults,nkVars,nkTimer,nkTput,nkAssert,nkExtract];
End;

Function GNew(Kind:Byte):PGNode;
Var
 N:PGNode;
Begin
 New(N);
 N^.Kind:=Kind;
 N^.Off:=False;
 N^.Open:=Kind in[nkPlan,nkGroup];
 N^.Mark:=False;
 N^.Props:=NIL;
 N^.Parent:=NIL;
 N^.First:=NIL;
 N^.Next:=NIL;
 GNew:=N;
End;

Procedure GFree(Var N:PGNode);
Var
 C,D:PGNode;
Begin
 If N=NIL Then Exit;
 C:=N^.First;
 While C<>NIL do Begin
  D:=C^.Next;
  GFree(C);
  C:=D;
 End;
 FreeItems(N^.Props);
 Dispose(N);
 N:=NIL;
End;

Function GFindProp(N:PGNode;Const Key:String):PItem;
Var
 P:PItem;
Begin
 GFindProp:=NIL;
 If N=NIL Then Exit;
 P:=N^.Props;
 While P<>NIL do Begin
  If PS(P^.A)=Key Then Begin
   GFindProp:=P;
   Exit;
  End;
  P:=P^.Next;
 End;
End;

Function GGet(N:PGNode;Const Key:String):String;
Var
 P:PItem;
Begin
 P:=GFindProp(N,Key);
 If P=NIL Then GGet:=''
          Else GGet:=PS(P^.B);
End;

Function GHas(N:PGNode;Const Key:String):Boolean;
Begin
 GHas:=GFindProp(N,Key)<>NIL;
End;

Procedure GAddProp(N:PGNode;Const Key,Value:String;Off:Boolean);
Begin
 AddItem(N^.Props,0,Key,Value,'','',0);
 LastItem^.Off:=Off;
End;

Procedure GSet(N:PGNode;Const Key,Value:String);
Var
 P:PItem;
Begin
 P:=GFindProp(N,Key);
 If P=NIL Then GAddProp(N,Key,Value,False)
          Else SetPStr(P^.B,Value);
End;

Procedure GDelKey(N:PGNode;Const Key:String);
Var
 P,Q,Prev:PItem;
Begin
 Prev:=NIL;
 P:=N^.Props;
 While P<>NIL do Begin
  Q:=P^.Next;
  If PS(P^.A)=Key Then Begin
   If Prev=NIL Then N^.Props:=Q
               Else Prev^.Next:=Q;
   P^.Next:=NIL;
   FreeItems(P);
  End
   Else
  Prev:=P;
  P:=Q;
 End;
End;

Function GCountKey(N:PGNode;Const Key:String):Integer;
Var
 P:PItem;
 C:Integer;
Begin
 C:=0;
 P:=N^.Props;
 While P<>NIL do Begin
  If PS(P^.A)=Key Then Inc(C);
  P:=P^.Next;
 End;
 GCountKey:=C;
End;

 { Proprietes sous la forme CLE=valeur|CLE=valeur }
Procedure GSetProps(N:PGNode;Const S:String);
Var
 I:Integer;
 T,K,V:String;
Begin
 I:=1;
 While I<=FieldCount(S,'|')do Begin
  T:=FieldOf(S,'|',I);
  If SplitAt(T,'=',K,V)Then Begin
   If K='VAR'Then GAddProp(N,K,V,False)
             Else GSet(N,K,V);
  End
   Else
  If T<>''Then GSet(N,T,'');
  Inc(I);
 End;
End;

Function GLastChild(P:PGNode):PGNode;
Var
 C:PGNode;
Begin
 C:=P^.First;
 If C<>NIL Then While C^.Next<>NIL do C:=C^.Next;
 GLastChild:=C;
End;

Function GPrev(N:PGNode):PGNode;
Var
 C:PGNode;
Begin
 GPrev:=NIL;
 If(N=NIL)or(N^.Parent=NIL)Then Exit;
 C:=N^.Parent^.First;
 If C=N Then Exit;
 While(C<>NIL)and(C^.Next<>N)do C:=C^.Next;
 GPrev:=C;
End;

Procedure GAppend(P,C:PGNode);
Var
 L:PGNode;
Begin
 C^.Parent:=P;
 C^.Next:=NIL;
 L:=GLastChild(P);
 If L=NIL Then P^.First:=C
          Else L^.Next:=C;
End;

Procedure GInsertAfter(Ref,C:PGNode);
Begin
 C^.Parent:=Ref^.Parent;
 C^.Next:=Ref^.Next;
 Ref^.Next:=C;
End;

Procedure GInsertBefore(Ref,C:PGNode);
Var
 P:PGNode;
Begin
 P:=GPrev(Ref);
 C^.Parent:=Ref^.Parent;
 C^.Next:=Ref;
 If P=NIL Then Ref^.Parent^.First:=C
          Else P^.Next:=C;
End;

Procedure GUnlink(N:PGNode);
Var
 P:PGNode;
Begin
 If N^.Parent=NIL Then Exit;
 P:=GPrev(N);
 If P=NIL Then N^.Parent^.First:=N^.Next
          Else P^.Next:=N^.Next;
 N^.Next:=NIL;
 N^.Parent:=NIL;
End;

Function GClone(N:PGNode):PGNode;
Var
 R,C:PGNode;
 P:PItem;
Begin
 R:=GNew(N^.Kind);
 R^.Off:=N^.Off;
 R^.Open:=N^.Open;
 P:=N^.Props;
 While P<>NIL do Begin
  GAddProp(R,PS(P^.A),PS(P^.B),P^.Off);
  P:=P^.Next;
 End;
 C:=N^.First;
 While C<>NIL do Begin
  GAppend(R,GClone(C));
  C:=C^.Next;
 End;
 GClone:=R;
End;

Function GIsAncestor(A,N:PGNode):Boolean;
Begin
 GIsAncestor:=False;
 While N<>NIL do Begin
  If N=A Then Begin
   GIsAncestor:=True;
   Exit;
  End;
  N:=N^.Parent;
 End;
End;

Function GHasChildKind(P:PGNode;K:Byte):Boolean;
Var
 C:PGNode;
Begin
 GHasChildKind:=False;
 C:=P^.First;
 While C<>NIL do Begin
  If C^.Kind=K Then GHasChildKind:=True;
  C:=C^.Next;
 End;
End;

Function GChildKind(P:PGNode;K:Byte):PGNode;
Var
 C:PGNode;
Begin
 GChildKind:=NIL;
 C:=P^.First;
 While C<>NIL do Begin
  If C^.Kind=K Then Begin
   GChildKind:=C;
   Exit;
  End;
  C:=C^.Next;
 End;
End;

 { Regles d'imbrication des elements (comme dans JMeter) }
Function GCanContain(P:PGNode;K:Byte;Ignore:PGNode):Boolean;
Var
 R:Boolean;
 C:PGNode;
Begin
 R:=False;
 If P<>NIL Then Case P^.Kind of
  nkPlan:R:=K in[nkGroup,nkHeaders,nkCookies,nkDefaults,nkVars,nkCsv,nkListener];
  nkGroup:R:=GIsStep(K)or(K in[nkHeaders,nkCsv,nkTimer,nkTput,nkAssert]);
  nkTx,nkOnce,nkIf,nkLoop,nkWhile,nkSimple:R:=GIsStep(K);
  nkHttp:R:=K in[nkHeaders,nkAssert,nkExtract,nkTimer];
  nkTcp,nkFile,nkExec,nkDns:R:=K in[nkAssert,nkExtract,nkTimer];
 End;
  { Un seul element de ce type par parent }
 If R and(K in[nkCookies,nkDefaults,nkTimer,nkTput])Then Begin
  C:=P^.First;
  While C<>NIL do Begin
   If(C^.Kind=K)and(C<>Ignore)Then R:=False;
   C:=C^.Next;
  End;
 End;
 GCanContain:=R;
End;

Function GKindName(K:Byte):String;
Begin
 Case K of
  nkPlan:GKindName:='Plan de test';
  nkGroup:GKindName:='Groupe d''unite~s';
  nkHttp:GKindName:='Reque^te HTTP';
  nkTcp:GKindName:='Reque^te TCP';
  nkFile:GKindName:='Acce`s fichier';
  nkExec:GKindName:='Exe~cution de programme';
  nkDns:GKindName:='Re~solution DNS';
  nkPause:GKindName:='Pause (Flow Control Action)';
  nkTx:GKindName:='Contro^leur de transaction';
  nkOnce:GKindName:='Contro^leur Une seule fois';
  nkIf:GKindName:='Contro^leur Si (If)';
  nkLoop:GKindName:='Contro^leur de boucle';
  nkWhile:GKindName:='Contro^leur Tant que (While)';
  nkSimple:GKindName:='Contro^leur simple';
  nkHeaders:GKindName:='Gestionnaire d''en-te^tes HTTP';
  nkCookies:GKindName:='Gestionnaire de te~moins HTTP';
  nkDefaults:GKindName:='Valeurs HTTP par de~faut';
  nkVars:GKindName:='Variables de~finies par l''utilisateur';
  nkCsv:GKindName:='Source de donne~es CSV';
  nkTimer:GKindName:='Minuterie';
  nkTput:GKindName:='Minuterie de de~bit constant';
  nkAssert:GKindName:='Assertion de re~ponse';
  nkExtract:GKindName:='Extracteur';
  nkListener:GKindName:='Re~cepteur';
  Else GKindName:='';
 End;
End;

Function GSecName(K:Byte):String;
Begin
 Case K of
  nkHttp:GSecName:='HTTP';
  nkTcp:GSecName:='TCP';
  nkFile:GSecName:='FILE';
  nkExec:GSecName:='EXEC';
  nkDns:GSecName:='DNS';
  nkPause:GSecName:='PAUSE';
  nkTx:GSecName:='TRANSACTION';
  nkOnce:GSecName:='ONCE';
  nkIf:GSecName:='IF';
  nkLoop:GSecName:='LOOP';
  nkWhile:GSecName:='WHILE';
  nkSimple:GSecName:='SIMPLE';
  Else GSecName:='';
 End;
End;

Function GEndName(K:Byte):String;
Begin
 Case K of
  nkTx:GEndName:='ENDTRANSACTION';
  nkOnce:GEndName:='ENDONCE';
  nkIf:GEndName:='ENDIF';
  nkLoop:GEndName:='ENDLOOP';
  nkWhile:GEndName:='ENDWHILE';
  Else GEndName:='ENDSIMPLE';
 End;
End;

Function GAssertDesc(N:PGNode):String;
Var
 T,V:String;
Begin
 T:=GGet(N,'TYPE');
 V:=GGet(N,'VALUE');
 If T='CODE'Then GAssertDesc:='Assertion : code = '+V Else
 If T='NOTCODE'Then GAssertDesc:='Assertion : code <> '+V Else
 If T='NOTCONTAINS'Then GAssertDesc:='Assertion : ne contient pas "'+V+'"' Else
 If T='EQUALS'Then GAssertDesc:='Assertion : e~gale "'+V+'"' Else
 If T='NOTEQUALS'Then GAssertDesc:='Assertion : diffe~rente de "'+V+'"' Else
 If T='HEADER'Then GAssertDesc:='Assertion d''en-te^te : "'+V+'"' Else
 If T='NOTHEADER'Then GAssertDesc:='Assertion d''en-te^te : sans "'+V+'"' Else
 If T='DURATION'Then GAssertDesc:='Assertion de dure~e : <= '+V+' ms' Else
 If T='MINSIZE'Then GAssertDesc:='Assertion de taille : >= '+V+' octets' Else
 If T='MAXSIZE'Then GAssertDesc:='Assertion de taille : <= '+V+' octets'
               Else GAssertDesc:='Assertion : contient "'+V+'"';
End;

 { Texte affiche dans l'arbre }
Function GLabel(N:PGNode):String;
Var
 S,T:String;
Begin
 S:='';
 Case N^.Kind of
  nkHeaders:S:='Gestionnaire d''en-te^tes HTTP ('+IStr(GCountKey(N,'HEADER'))+')';
  nkCookies:S:='Gestionnaire de te~moins HTTP';
  nkDefaults:S:='Valeurs HTTP par de~faut';
  nkVars:S:='Variables de~finies par l''utilisateur ('+IStr(GCountKey(N,'VAR'))+')';
  nkCsv:S:='Source CSV : '+GGet(N,'FILE');
  nkTimer:Begin
   T:=GGet(N,'TIMER');
   If T='UNIFORM'Then S:='Minuterie ale~atoire uniforme ('+GGet(N,'TIMERDELAY')+' + 0..'+
                       GGet(N,'TIMERRANGE')+' ms)' Else
   If T='GAUSSIAN'Then S:='Minuterie gaussienne ('+GGet(N,'TIMERDELAY')+' ms, e~cart '+
                        GGet(N,'TIMERRANGE')+')'
                  Else S:='Minuterie constante ('+GGet(N,'TIMERDELAY')+' ms)';
  End;
  nkTput:S:='Minuterie de de~bit constant ('+GGet(N,'THROUGHPUT')+'/min)';
  nkAssert:S:=GAssertDesc(N);
  nkExtract:Begin
   T:=GGet(N,'TYPE');
   If T='JSON'Then S:='Extracteur JSON : '+GGet(N,'VAR')+' = '+GGet(N,'PATH') Else
   If T='HEADER'Then S:='Extracteur d''en-te^te : '+GGet(N,'VAR')+' = '+GGet(N,'HEADER') Else
   If T='REGEX'Then S:='Extracteur d''expression re~gulie`re : '+GGet(N,'VAR')
               Else S:='Extracteur par bornes : '+GGet(N,'VAR');
  End;
  Else Begin
   S:=GGet(N,'NAME');
   If S=''Then S:=GKindName(N^.Kind);
  End;
 End;
 GLabel:=S;
End;

{ --- Ecriture de l'arbre au format PMT ------------------------------- }

Procedure GWriteKV(Var F:Text;Off:Boolean;Const Key,Value:String);
Begin
 If Off Then Write(F,'-');
 WriteLn(F,Key,'=',Value);
End;

Procedure GWriteProps(Var F:Text;N:PGNode;Off:Boolean);
Var
 P:PItem;
Begin
 P:=N^.Props;
 While P<>NIL do Begin
  If PS(P^.B)<>''Then GWriteKV(F,Off or P^.Off,PS(P^.A),PS(P^.B));
  P:=P^.Next;
 End;
End;

 { Elements rattaches a une section (en-tetes, minuteries, assertions...) }
Procedure GWriteItem(Var F:Text;C:PGNode);
Var
 T:String;
Begin
 Case C^.Kind of
  nkHeaders,nkVars,nkDefaults:GWriteProps(F,C,C^.Off);
  nkCookies:GWriteKV(F,C^.Off,'COOKIES','true');
  nkTimer:Begin
   T:=GGet(C,'TIMER');
   If T=''Then T:='CONSTANT';
   GWriteKV(F,C^.Off,'TIMER',T);
   WriteLn(F,'TIMERDELAY=',StrToLong(GGet(C,'TIMERDELAY'),0));
   WriteLn(F,'TIMERRANGE=',StrToLong(GGet(C,'TIMERRANGE'),0));
  End;
  nkTput:GWriteKV(F,C^.Off,'THROUGHPUT',GGet(C,'THROUGHPUT'));
  nkAssert:Begin
   T:=GGet(C,'TYPE');
   If T=''Then T:='CONTAINS';
   GWriteKV(F,C^.Off,'ASSERT_'+T,GGet(C,'VALUE'));
  End;
  nkExtract:Begin
   T:=GGet(C,'TYPE');
   If T='JSON'Then GWriteKV(F,C^.Off,'EXTRACT_JSON',GGet(C,'VAR')+'|'+GGet(C,'PATH')+'|'+GGet(C,'DEFAULT')) Else
   If T='HEADER'Then GWriteKV(F,C^.Off,'EXTRACT_HEADER',GGet(C,'VAR')+'|'+GGet(C,'HEADER')+'|'+
                              GGet(C,'DEFAULT')) Else
   If T='REGEX'Then GWriteKV(F,C^.Off,'EXTRACT_REGEX',GGet(C,'VAR')+'|'+GGet(C,'REGEX')+'|'+
                             IStr(StrToLong(GGet(C,'MATCH'),1))+'|'+GGet(C,'DEFAULT'))
    Else GWriteKV(F,C^.Off,'EXTRACT',GGet(C,'VAR')+'|'+GGet(C,'LEFT')+'|'+GGet(C,'RIGHT')+'|'+
                  IStr(StrToLong(GGet(C,'MATCH'),1))+'|'+GGet(C,'DEFAULT'));
  End;
 End;
End;

Procedure GWriteItems(Var F:Text;N:PGNode);
Var
 C:PGNode;
Begin
 C:=N^.First;
 While C<>NIL do Begin
  If GIsItem(C^.Kind)Then GWriteItem(F,C);
  C:=C^.Next;
 End;
End;

Procedure GWriteSection(Var F:Text;N:PGNode;Const Sec:String);
Begin
 WriteLn(F);
 If N^.Off Then WriteLn(F,'[-',Sec,']')
           Else WriteLn(F,'[',Sec,']');
 GWriteProps(F,N,False);
End;

Procedure GWriteCsvs(Var F:Text;N:PGNode);
Var
 C:PGNode;
Begin
 C:=N^.First;
 While C<>NIL do Begin
  If C^.Kind=nkCsv Then GWriteSection(F,C,'CSV');
  C:=C^.Next;
 End;
End;

Procedure GWriteStep(Var F:Text;N:PGNode);
Var
 C:PGNode;
Begin
 GWriteSection(F,N,GSecName(N^.Kind));
 GWriteItems(F,N);
 If GIsCtl(N^.Kind)Then Begin
  C:=N^.First;
  While C<>NIL do Begin
   If GIsStep(C^.Kind)Then GWriteStep(F,C);
   C:=C^.Next;
  End;
  WriteLn(F);
  WriteLn(F,'[',GEndName(N^.Kind),']');
 End;
End;

Function GWriteFile(Const FileName:String;Root:PGNode):Boolean;
Var
 F:Text;
 C,D:PGNode;
Begin
 GWriteFile:=False;
 Assign(F,FileName);
 {$I-}Rewrite(F);{$I+}
 If IOResult<>0 Then Exit;
 WriteLn(F,'; Plan de test PMETER ',PMeterVersion,' - ',DateTimeStr);
 WriteLn(F);
 WriteLn(F,'[PLAN]');
 GWriteProps(F,Root,False);
 If Not GHasChildKind(Root,nkCookies)Then WriteLn(F,'COOKIES=false');
 GWriteItems(F,Root);
 GWriteCsvs(F,Root);
 C:=Root^.First;
 While C<>NIL do Begin
  If C^.Kind=nkGroup Then Begin
   GWriteSection(F,C,'THREADGROUP');
   GWriteItems(F,C);
   GWriteCsvs(F,C);
   D:=C^.First;
   While D<>NIL do Begin
    If GIsStep(D^.Kind)Then GWriteStep(F,D);
    D:=D^.Next;
   End;
  End;
  C:=C^.Next;
 End;
 C:=Root^.First;
 While C<>NIL do Begin
  If C^.Kind=nkListener Then GWriteSection(F,C,'LISTENER');
  C:=C^.Next;
 End;
 {$I-}Close(F);{$I+}
 GWriteFile:=IOResult=0;
End;

{ --- Lecture d'un fichier PMT dans l'arbre --------------------------- }

Function GChildOrNew(P:PGNode;K:Byte):PGNode;
Var
 C:PGNode;
Begin
 C:=GChildKind(P,K);
 If C=NIL Then Begin
  C:=GNew(K);
  GAppend(P,C);
 End;
 GChildOrNew:=C;
End;

 { Cle d'element (en-tete, minuterie, assertion, extracteur) : ajoute
   l'enfant correspondant. Retourne False si la cle n'en est pas une. }
Function GReadItemKey(P:PGNode;Const Key,Value:String;Off:Boolean):Boolean;
Var
 C:PGNode;
 T:String;
Begin
 GReadItemKey:=True;
 If Key='HEADER'Then Begin
  C:=GChildOrNew(P,nkHeaders);
  GAddProp(C,'HEADER',Value,Off);
 End
  Else
 If(Key='TIMER')or(Key='TIMERDELAY')or(Key='TIMERRANGE')or((Key='THINK')and(P^.Kind=nkGroup))Then Begin
  C:=GChildOrNew(P,nkTimer);
  If Key='TIMER'Then Begin
   T:=UpStr(Value);
   If(T='UNIFORM')or(T='UNIFORME')or(T='RANDOM')Then T:='UNIFORM' Else
   If(T='GAUSSIAN')or(T='GAUSSIEN')Then T:='GAUSSIAN'
                                   Else T:='CONSTANT';
   GSet(C,'TIMER',T);
   If Off Then C^.Off:=True;
  End
   Else
  If Key='TIMERRANGE'Then GSet(C,'TIMERRANGE',Value)
   Else
  Begin
   GSet(C,'TIMERDELAY',Value);
   If Not GHas(C,'TIMER')Then GSet(C,'TIMER','CONSTANT');
  End;
 End
  Else
 If(Key='THROUGHPUT')and(P^.Kind=nkGroup)Then Begin
  C:=GChildOrNew(P,nkTput);
  GSet(C,'THROUGHPUT',Value);
  C^.Off:=Off;
 End
  Else
 If Copy(Key,1,7)='ASSERT_'Then Begin
  T:=Copy(Key,8,255);
  If T='RESPONSECODE'Then T:='CODE' Else
  If T='TEXT'Then T:='CONTAINS' Else
  If T='MAXTIME'Then T:='DURATION' Else
  If T='SIZE'Then T:='MINSIZE';
  C:=GNew(nkAssert);
  GSet(C,'TYPE',T);
  GSet(C,'VALUE',Value);
  C^.Off:=Off;
  GAppend(P,C);
 End
  Else
 If Copy(Key,1,7)='EXTRACT'Then Begin
  C:=GNew(nkExtract);
  C^.Off:=Off;
  GAppend(P,C);
  GSet(C,'VAR',FieldOf(Value,'|',1));
  If Key='EXTRACT_JSON'Then Begin
   GSet(C,'TYPE','JSON');
   GSet(C,'PATH',FieldOf(Value,'|',2));
   GSet(C,'DEFAULT',FieldOf(Value,'|',3));
  End
   Else
  If Key='EXTRACT_HEADER'Then Begin
   GSet(C,'TYPE','HEADER');
   GSet(C,'HEADER',FieldOf(Value,'|',2));
   GSet(C,'DEFAULT',FieldOf(Value,'|',3));
  End
   Else
  If Key='EXTRACT_REGEX'Then Begin
   GSet(C,'TYPE','REGEX');
   GSet(C,'REGEX',FieldOf(Value,'|',2));
   GSet(C,'MATCH',FieldOf(Value,'|',3));
   GSet(C,'DEFAULT',FieldOf(Value,'|',4));
  End
   Else
  Begin
   GSet(C,'TYPE','BOUNDARY');
   GSet(C,'LEFT',FieldOf(Value,'|',2));
   GSet(C,'RIGHT',FieldOf(Value,'|',3));
   GSet(C,'MATCH',FieldOf(Value,'|',4));
   GSet(C,'DEFAULT',FieldOf(Value,'|',5));
  End;
 End
  Else
 GReadItemKey:=False;
End;

 { Normalisation des synonymes de cles }
Function GNormKey(K:Byte;Const Key:String):String;
Var
 R:String;
Begin
 R:=Key;
 If(R='LABEL')or(R='NOM')Then R:='NAME' Else
 If R='THINKTIME'Then R:='THINK';
 Case K of
  nkPlan:If R='CONSECUTIVE'Then R:='SERIAL' Else
         If R='APDEX_SATISFIED'Then R:='APDEX_T' Else
         If R='APDEX_TOLERATED'Then R:='APDEX_F' Else
         If R='DESCRIPTION'Then R:='COMMENT' Else
         If R='DEFAULTURL'Then R:='BASEURL' Else
         If R='VARIABLE'Then R:='VAR';
  nkGroup:If(R='USERS')or(R='UNITES')Then R:='THREADS' Else
          If R='RAMP'Then R:='RAMPUP' Else
          If(R='COUNT')or(R='ITERATIONS')Then R:='LOOPS' Else
          If R='DUREE'Then R:='DURATION' Else
          If R='DELAI'Then R:='DELAY';
  nkHttp:If R='PATH'Then R:='URL' Else
         If R='FOLLOWREDIRECTS'Then R:='FOLLOW';
  nkTcp:If R='SERVER'Then R:='HOST' Else
        If(R='REQUEST')or(R='DATA')Then R:='SEND';
  nkDns:If R='SERVER'Then R:='HOST';
  nkFile:If(R='FILE')or(R='FICHIER')Then R:='PATH' Else
         If R='TAILLE'Then R:='SIZE';
  nkExec:If(R='COMMAND')or(R='PROGRAMME')Then R:='PROGRAM' Else
         If(R='ARGS')or(R='ARGUMENTS')Then R:='PARAMS' Else
         If R='RETURNCODE'Then R:='EXITCODE';
  nkPause:If(R='DELAY')or(R='DUREE')Then R:='DURATION';
  nkLoop:If(R='LOOPS')or(R='ITERATIONS')Then R:='COUNT';
  nkIf,nkWhile:If R='IF'Then R:='CONDITION';
  nkCsv:If(R='FILENAME')or(R='FICHIER')Then R:='FILE' Else
        If(R='VARIABLES')or(R='NAMES')Then R:='VARS' Else
        If R='DELIM'Then R:='DELIMITER';
  nkListener:If R='FICHIER'Then R:='FILE';
 End;
 GNormKey:=R;
End;

Function GReadFile(Const FileName:String):PGNode;
Var
 F:Text;
 Line,Sec,Key,Value:String;
 Root,Cur,Grp,N:PGNode;
 Stack:Array[1..32] of PGNode;
 Depth,P:Integer;
 Off,KeyOff,CookieSeen:Boolean;
 K:Byte;
Begin
 GReadFile:=NIL;
 Assign(F,FileName);
 {$I-}Reset(F);{$I+}
 If IOResult<>0 Then Exit;
 Root:=GNew(nkPlan);
 GSet(Root,'NAME','Plan de test');
 Cur:=Root;
 Grp:=NIL;
 Depth:=0;
 CookieSeen:=False;
 While Not EOF(F)do Begin
  ReadLn(F,Line);
  Line:=Trim(Line);
  If(Line='')or(Line[1]in[';','#'])or(Copy(Line,1,2)='//')Then Continue;
  If Line[1]='['Then Begin
   P:=Pos(']',Line);
   If P=0 Then P:=Length(Line)+1;
   Sec:=UpStr(Trim(Copy(Line,2,P-2)));
   Off:=(Sec<>'')and(Sec[1]='-');
   If Off Then Sec:=Trim(Copy(Sec,2,255));
   K:=0;
   If(Sec='PLAN')or(Sec='TESTPLAN')Then Begin
    Cur:=Root;
    Continue;
   End;
   If(Sec='VARIABLES')or(Sec='VARS')Then Begin
    Cur:=GNew(nkVars);
    Cur^.Off:=Off;
    GAppend(Root,Cur);
    Continue;
   End;
   If(Sec='THREADGROUP')or(Sec='GROUP')or(Sec='GROUPE')Then Begin
    Grp:=GNew(nkGroup);
    Grp^.Off:=Off;
    GSet(Grp,'NAME','Groupe d''unites');
    GAppend(Root,Grp);
    Depth:=1;
    Stack[1]:=Grp;
    Cur:=Grp;
    Continue;
   End;
   If(Sec='HTTP')or(Sec='REQUEST')or(Sec='HTTPREQUEST')Then K:=nkHttp Else
   If Sec='TCP'Then K:=nkTcp Else
   If(Sec='FILE')or(Sec='FICHIER')Then K:=nkFile Else
   If(Sec='EXEC')or(Sec='PROCESS')Then K:=nkExec Else
   If Sec='DNS'Then K:=nkDns Else
   If Sec='PAUSE'Then K:=nkPause Else
   If Sec='TRANSACTION'Then K:=nkTx Else
   If(Sec='ONCE')or(Sec='ONCEONLY')Then K:=nkOnce Else
   If(Sec='IF')or(Sec='SI')Then K:=nkIf Else
   If(Sec='LOOP')or(Sec='BOUCLE')Then K:=nkLoop Else
   If(Sec='WHILE')or(Sec='TANTQUE')Then K:=nkWhile Else
   If(Sec='SIMPLE')or(Sec='CONTROLLER')Then K:=nkSimple;
   If K<>0 Then Begin
    If Grp=NIL Then Begin
     Grp:=GNew(nkGroup);
     GSet(Grp,'NAME','Groupe d''unites');
     GAppend(Root,Grp);
     Depth:=1;
     Stack[1]:=Grp;
    End;
    N:=GNew(K);
    N^.Off:=Off;
    GAppend(Stack[Depth],N);
    If GIsCtl(K)and(Depth<32)Then Begin
     Inc(Depth);
     Stack[Depth]:=N;
     N^.Open:=True;
    End;
    Cur:=N;
    Continue;
   End;
   If(Copy(Sec,1,3)='END')or(Sec='/TRANSACTION')Then Begin
    If Depth>1 Then Dec(Depth);
    Cur:=NIL;
    Continue;
   End;
   If(Sec='CSV')or(Sec='CSVDATASET')Then Begin
    Cur:=GNew(nkCsv);
    Cur^.Off:=Off;
    If Grp=NIL Then GAppend(Root,Cur)
               Else GAppend(Grp,Cur);
    Continue;
   End;
   If(Sec='LISTENER')or(Sec='RECEPTEUR')Then Begin
    Cur:=GNew(nkListener);
    Cur^.Off:=Off;
    GSet(Cur,'NAME','Rapport de synthese');
    GSet(Cur,'TYPE','SUMMARY');
    GAppend(Root,Cur);
    Continue;
   End;
   Cur:=NIL;
   Continue;
  End;
  If Cur=NIL Then Continue;
  P:=Pos('=',Line);
  If P=0 Then Continue;
  Key:=UpStr(Trim(Copy(Line,1,P-1)));
  Value:=Trim(Copy(Line,P+1,255));
  If(Length(Value)>=2)and(Value[1]='"')and(Value[Length(Value)]='"')Then
   Value:=Copy(Value,2,Length(Value)-2);
  KeyOff:=(Key<>'')and(Key[1]='-');
  If KeyOff Then Key:=Copy(Key,2,255);
  Key:=GNormKey(Cur^.Kind,Key);
  Case Cur^.Kind of
   nkPlan:Begin
    If(Key='BASEURL')or(Key='PROXY')or(Key='KEEPALIVE')or(Key='TIMEOUT')or
      (Key='CONNECTTIMEOUT')or(Key='USERAGENT')Then Begin
     N:=GChildOrNew(Root,nkDefaults);
     GSet(N,Key,Value);
     If KeyOff Then N^.Off:=True;
    End
     Else
    If Key='COOKIES'Then Begin
     CookieSeen:=True;
     If StrToBool(Value,True)or KeyOff Then Begin
      N:=GChildOrNew(Root,nkCookies);
      N^.Off:=KeyOff;
     End;
    End
     Else
    If Key='VAR'Then GAddProp(GChildOrNew(Root,nkVars),'VAR',Value,KeyOff) Else
    If Key='HEADER'Then GAddProp(GChildOrNew(Root,nkHeaders),'HEADER',Value,KeyOff)
     Else GSet(Root,Key,Value);
   End;
   nkVars:GAddProp(Cur,'VAR',Key+'='+Value,KeyOff);
   nkCsv:Begin
    If Key='DELIMITER'Then Begin
     If Value=''Then Value:=',';
    End;
    GSet(Cur,Key,Value);
   End;
   nkListener:Begin
    If Key='TYPE'Then Value:=ListenerTypeName(ParseListenerType(Value));
    GSet(Cur,Key,Value);
   End;
   Else Begin
    If Not GReadItemKey(Cur,Key,Value,KeyOff)Then Begin
     If Key='PARAM'Then GAddProp(Cur,Key,Value,KeyOff) Else
     If(Key='PORT')and(Cur^.Kind=nkTcp)Then GSet(Cur,'HOST',GGet(Cur,'HOST')+':'+Value) Else
     If Key='ONERROR'Then GSet(Cur,Key,UpStr(Value)) Else
     If Key='METHOD'Then GSet(Cur,Key,UpStr(Value)) Else
     If Key='MODE'Then GSet(Cur,Key,UpStr(Value))
                  Else GSet(Cur,Key,Value);
    End;
   End;
  End;
 End;
 Close(F);
 If Not CookieSeen Then GChildOrNew(Root,nkCookies);
 GReadFile:=Root;
End;

 { Nouveau noeud a partir d'un modele du menu Ajouter }
Function GFromTpl(T:Integer):PGNode;
Var
 N:PGNode;
Begin
 N:=GNew(TplKind[T]);
 GSetProps(N,TplProps[T]);
 GFromTpl:=N;
End;

{ -------------------------------------------------------------------
  Interface graphique : commandes, menus deroulants et contextuels
  ------------------------------------------------------------------- }

Const
  { Fichier }
 cmNew=1;
 cmOpen=2;
 cmMerge=3;
 cmReload=4;
 cmSave=5;
 cmSaveAs=6;
 cmExportJmx=7;
 cmPlanText=8;
 cmQuit=9;
  { Edition }
 cmUndo=10;
 cmRedo=11;
 cmCut=12;
 cmCopy=13;
 cmPaste=14;
 cmDup=15;
 cmDelete=16;
 cmRename=17;
 cmToggle=18;
 cmMoveUp=19;
 cmMoveDown=20;
 cmExpandAll=21;
 cmCollapseAll=22;
 cmAddMenu=23;
 cmContext=24;
 cmSelAll=25;
  { Rechercher }
 cmFind=30;
 cmFindNext=31;
 cmReplace=32;
 cmClearFind=33;
  { Execution }
 cmStart=40;
 cmStartNoPause=41;
 cmValidate=42;
 cmStartGroup=43;
 cmStop=44;
 cmShutdown=45;
 cmClear=46;
 cmOverrides=47;
 cmCheckPlan=48;
  { Resultats }
 cmCharts=50;
 cmHtml=51;
 cmLoadJtl=52;
 cmExportCsv=53;
 cmTextReport=54;
 cmLog=55;
 cmTpl=60;          { 60..64 : modeles de plans }
 cmRecent=70;       { 70..75 : fichiers recents }
  { Options }
 cmPrefs=80;
 cmOptToolbar=81;
 cmOptOpenHtml=82;
 cmOptKeepBody=83;
 cmOptConfirm=84;
  { Outils }
 cmFunctions=90;
 cmWizard=91;
 cmSamplePlan=92;
  { Aide }
 cmHelp=100;
 cmKeys=101;
 cmCmdLine=102;
 cmWeb=103;
 cmAbout=104;
  { Vues des recepteurs }
 cmChart=200;       { 200..205 : type de graphique }
 cmLstClear=210;
 cmLstCsv=211;
 cmLstCopy=212;
 cmLstGenHtml=213;
 cmLstOpenFile=214;
  { Champs de saisie }
 cmFCut=220;
 cmFCopy=221;
 cmFPaste=222;
 cmFSelAll=223;
 cmFClear=224;
  { Boites de dialogue }
 cmOk=250;
 cmCancel=251;
 cmYes=252;
 cmNo=253;
 cmBrowse=260;
  { Ajout d'elements et insertion d'un parent }
 cmAdd=1000;        { 1000+modele }
 cmWrap=1100;       { 1100+modele }
 cmItem=5000;       { 5000+n : choix dans une liste deroulante }
 cmFunc=5100;       { 5100+n : insertion d'une fonction }

 MaxMenus=48;
 MaxMItems=360;
 mfSep=1;
 MaxFuncs=12;
 FuncText:Array[1..MaxFuncs] of String[40]=(
  '${__threadNum}','${__iteration}','${__Random(1,100)}','${__RandomString(8)}',
  '${__time}','${__counter}','${__UUID}','${__env(NOM)}','${__P(nom,defaut)}',
  '${__groupName}','${__threadNum}-${__iteration}','${variable}');
 FuncDesc:Array[1..MaxFuncs] of String[46]=(
  'Nume~ro de l''unite~','Nume~ro de l''ite~ration','Nombre ale~atoire',
  'Chai^ne ale~atoire','Horodatage (ms)','Compteur global','Identifiant unique (UUID)',
  'Variable d''environnement','Proprie~te~ avec de~faut','Nom du groupe','Unite~-ite~ration',
  'Re~fe~rence a` une variable');

Type
 TMItem=Record
  Text:String[46];
  Hot:String[14];
  Cmd:Word;
  Sub:Byte;
  Flags:Byte;
 End;
 TMItems=Array[1..MaxMItems] of TMItem;
 TMLevel=Record
  M:Integer;
  X,Y,W,H:Integer;
  Sel:Integer;
 End;

Var
 MItems:^TMItems;
 MFirst,MCount:Array[1..MaxMenus] of Integer;
 MenuN,MItemN:Integer;
 BarN:Integer;
 BarMenu:Array[1..9] of Byte;
 BarTitle:Array[1..9] of String[14];
 BarX:Array[1..10] of Integer;
 MLv:Array[1..6] of TMLevel;
 MDepth:Integer;
 mnAdd,mnWrap,mnRecent,mnCtx,mnList,mnFunc,mnFile:Integer;
 MDynBase:Integer;

Function GCmdEnabled(Cmd:Word):Boolean;Forward;
Function GCmdChecked(Cmd:Word):Boolean;Forward;
Procedure GRedrawAll;Forward;

Function MNew:Integer;
Begin
 Inc(MenuN);
 MFirst[MenuN]:=MItemN+1;
 MCount[MenuN]:=0;
 MNew:=MenuN;
End;

Procedure MAdd(M:Integer;Const Text,Hot:String;Cmd:Word);
Begin
 If MItemN>=MaxMItems Then Exit;
 Inc(MItemN);
 MItems^[MItemN].Text:=Text;
 MItems^[MItemN].Hot:=Fr(Hot);
 MItems^[MItemN].Cmd:=Cmd;
 MItems^[MItemN].Sub:=0;
 MItems^[MItemN].Flags:=0;
 Inc(MCount[M]);
End;

Procedure MSep(M:Integer);
Begin
 MAdd(M,'','',0);
 MItems^[MItemN].Flags:=mfSep;
End;

Procedure MSub(M:Integer;Const Text:String;Sub:Integer);
Begin
 MAdd(M,Text,'',0);
 MItems^[MItemN].Sub:=Sub;
End;

 { Menu dynamique (contextuel, liste, fichiers recents) : reutilise la
   zone situee apres les menus fixes }
Function MDyn:Integer;
Begin
 MItemN:=MDynBase;
 MenuN:=mnCtx-1;
 MDyn:=MNew;
End;

Function MItem(M,I:Integer):Integer;
Begin
 MItem:=MFirst[M]+I-1;
End;

Function MEnabled(M,I:Integer):Boolean;
Var
 P,J:Integer;
Begin
 P:=MItem(M,I);
 If(MItems^[P].Flags and mfSep)<>0 Then MEnabled:=False Else
 If MItems^[P].Sub<>0 Then Begin
  MEnabled:=False;
  For J:=1 to MCount[MItems^[P].Sub]do If MEnabled(MItems^[P].Sub,J)Then Begin
   MEnabled:=True;
   Exit;
  End;
 End
  Else
 If MItems^[P].Cmd=0 Then MEnabled:=False
                     Else MEnabled:=GCmdEnabled(MItems^[P].Cmd);
End;

Procedure MMeasure(M:Integer;Var W,H:Integer);
Var
 I,P,L,LH:Integer;
Begin
 L:=0;
 LH:=0;
 H:=4;
 For I:=1 to MCount[M]do Begin
  P:=MItem(M,I);
  If(MItems^[P].Flags and mfSep)<>0 Then Inc(H,7)
   Else
  Begin
   Inc(H,GuRowH+2);
   If Length(Fr(MItems^[P].Text))>L Then L:=Length(Fr(MItems^[P].Text));
   If Length(MItems^[P].Hot)>LH Then LH:=Length(MItems^[P].Hot);
  End;
 End;
 W:=L*8+LH*8+48;
 If W<130 Then W:=130;
 If W>GuW-4 Then W:=GuW-4;
End;

Function MItemY(L,I:Integer):Integer;
Var
 J,Y,P:Integer;
Begin
 Y:=MLv[L].Y+2;
 For J:=1 to I-1 do Begin
  P:=MItem(MLv[L].M,J);
  If(MItems^[P].Flags and mfSep)<>0 Then Inc(Y,7)
                                    Else Inc(Y,GuRowH+2);
 End;
 MItemY:=Y;
End;

Function MItemAt(L,X,Y:Integer):Integer;
Var
 I,Y0,P,H:Integer;
Begin
 MItemAt:=0;
 If Not GuIn(X,Y,MLv[L].X,MLv[L].Y,MLv[L].X+MLv[L].W-1,MLv[L].Y+MLv[L].H-1)Then Exit;
 Y0:=MLv[L].Y+2;
 For I:=1 to MCount[MLv[L].M]do Begin
  P:=MItem(MLv[L].M,I);
  If(MItems^[P].Flags and mfSep)<>0 Then H:=7
                                    Else H:=GuRowH+2;
  If(Y>=Y0)and(Y<Y0+H)Then Begin
   MItemAt:=I;
   Exit;
  End;
  Inc(Y0,H);
 End;
End;

Procedure MDrawItem(L,I:Integer);
Var
 P,Y,X1,X2:Integer;
 C:Byte;
 En,Sel:Boolean;
Begin
 P:=MItem(MLv[L].M,I);
 Y:=MItemY(L,I);
 X1:=MLv[L].X+2;
 X2:=MLv[L].X+MLv[L].W-3;
 If(MItems^[P].Flags and mfSep)<>0 Then Begin
  GuBar(X1,Y,X2,Y+6,ucLight);
  GuLine(X1+2,Y+3,X2-2,Y+3,ucDark);
  GuLine(X1+2,Y+4,X2-2,Y+4,ucWhite);
  Exit;
 End;
 En:=MEnabled(MLv[L].M,I);
 Sel:=MLv[L].Sel=I;
 If Sel Then Begin
  GuBar(X1,Y,X2,Y+GuRowH+1,ucBlue);
  If En Then C:=ucWhite
        Else C:=ucLight;
 End
  Else
 Begin
  GuBar(X1,Y,X2,Y+GuRowH+1,ucLight);
  If En Then C:=ucBlack
        Else C:=ucDark;
 End;
 If(Not Sel)and Not En Then GuText(X1+21,Y+5,Fr(MItems^[P].Text),ucWhite);
 GuText(X1+20,Y+4,Fr(MItems^[P].Text),C);
 If MItems^[P].Hot<>''Then
  GuText(X2-6-Length(MItems^[P].Hot)*8,Y+4,MItems^[P].Hot,C);
 If MItems^[P].Sub<>0 Then GuArrow(X2-7,Y+7,2,C)
  Else
 If(MItems^[P].Cmd<>0)and GCmdChecked(MItems^[P].Cmd)Then Begin
  GuLine(X1+5,Y+7,X1+8,Y+10,C);
  GuLine(X1+5,Y+8,X1+8,Y+11,C);
  GuLine(X1+8,Y+10,X1+14,Y+3,C);
  GuLine(X1+8,Y+11,X1+14,Y+4,C);
 End;
End;

Procedure MDrawLevel(L:Integer);
Var
 I:Integer;
Begin
 GuBegin;
 With MLv[L] do Begin
  GuBar(X+3,Y+H,X+W+2,Y+H+2,ucDark);
  GuBar(X+W,Y+3,X+W+2,Y+H+2,ucDark);
  GuBar(X,Y,X+W-1,Y+H-1,ucLight);
  GuRect(X,Y,X+W-1,Y+H-1,ucBlack);
  GuBevel(X+1,Y+1,X+W-2,Y+H-2,True);
 End;
 For I:=1 to MCount[MLv[L].M]do MDrawItem(L,I);
 GuEnd;
End;

Procedure MOpenLevel(M,X,Y:Integer);
Var
 W,H:Integer;
Begin
 If MDepth>=6 Then Exit;
 MMeasure(M,W,H);
 Inc(MDepth);
 If X+W+3>GuW Then X:=GuW-W-3;
 If X<0 Then X:=0;
 If Y+H+3>GuH Then Y:=GuH-H-3;
 If Y<0 Then Y:=0;
 MLv[MDepth].M:=M;
 MLv[MDepth].X:=X;
 MLv[MDepth].Y:=Y;
 MLv[MDepth].W:=W;
 MLv[MDepth].H:=H;
 MLv[MDepth].Sel:=0;
 MDrawLevel(MDepth);
End;

 { Ouvre le sous-menu de l'element selectionne du niveau L }
Procedure MOpenSub(L:Integer);
Var
 P,X:Integer;
 W,H:Integer;
Begin
 P:=MItem(MLv[L].M,MLv[L].Sel);
 If(MItems^[P].Sub=0)or Not MEnabled(MLv[L].M,MLv[L].Sel)Then Exit;
 MMeasure(MItems^[P].Sub,W,H);
 X:=MLv[L].X+MLv[L].W-4;
 If X+W+3>GuW Then X:=MLv[L].X-W+4;
 MOpenLevel(MItems^[P].Sub,X,MItemY(L,MLv[L].Sel)-3);
End;

Procedure MCloseTo(L:Integer);
Var
 I:Integer;
Begin
 If MDepth<=L Then Exit;
 MDepth:=L;
 GuBegin;
 GRedrawAll;
 For I:=1 to MDepth do MDrawLevel(I);
 GuEnd;
End;

Procedure MSetSel(L,I:Integer);
Var
 Old:Integer;
Begin
 If MLv[L].Sel=I Then Exit;
 Old:=MLv[L].Sel;
 MLv[L].Sel:=I;
 GuBegin;
 If Old>0 Then MDrawItem(L,Old);
 If I>0 Then MDrawItem(L,I);
 GuEnd;
End;

Procedure MMove(L,D:Integer);
Var
 I,N,K:Integer;
Begin
 N:=MCount[MLv[L].M];
 If N=0 Then Exit;
 I:=MLv[L].Sel;
 K:=0;
 Repeat
  Inc(I,D);
  If I<1 Then I:=N;
  If I>N Then I:=1;
  Inc(K);
 Until((MItems^[MItem(MLv[L].M,I)].Flags and mfSep)=0)or(K>N);
 MSetSel(L,I);
End;

Function GMenuBarAt(X,Y:Integer):Integer;
Var
 I:Integer;
Begin
 GMenuBarAt:=0;
 If(Y<0)or(Y>15)Then Exit;
 For I:=1 to BarN do If(X>=BarX[I])and(X<BarX[I+1])Then GMenuBarAt:=I;
End;

 { Menu surgissant. Retour : commande (>0), 0 = annule,
   -1 = menu de gauche, -2 = menu de droite, -(100+n) = menu n de la barre }
Function GPopup(M,X,Y,Bar:Integer):LongInt;
Var
 E:TGEvent;
 L,I,P,K:Integer;
 C:Char;
 Found:Boolean;

 Function Activate(Lv,It:Integer):LongInt;
 Var
  Q:Integer;
 Begin
  Activate:=0;
  Q:=MItem(MLv[Lv].M,It);
  If Not MEnabled(MLv[Lv].M,It)Then Exit;
  If MItems^[Q].Sub<>0 Then Begin
   MSetSel(Lv,It);
   MCloseTo(Lv);
   MOpenSub(Lv);
   If MDepth>Lv Then MMove(MDepth,1);
  End
   Else
  Activate:=MItems^[Q].Cmd;
 End;

Begin
 GPopup:=0;
 MDepth:=0;
 MOpenLevel(M,X,Y);
 If MCount[M]=0 Then Begin
  MCloseTo(0);
  Exit;
 End;
 Repeat
  GuWait(E);
  Case E.What of
   evMove:Begin
    Found:=False;
    For L:=MDepth downto 1 do If Not Found Then Begin
     I:=MItemAt(L,E.X,E.Y);
     If I>0 Then Begin
      Found:=True;
      If(MItems^[MItem(MLv[L].M,I)].Flags and mfSep)=0 Then Begin
       If(L<MDepth)and(MLv[L].Sel<>I)Then MCloseTo(L);
       MSetSel(L,I);
       If(L=MDepth)and(MItems^[MItem(MLv[L].M,I)].Sub<>0)Then MOpenSub(L);
      End;
     End;
    End;
    If Not Found and(Bar>0)Then Begin
     K:=GMenuBarAt(E.X,E.Y);
     If(K>0)and(K<>Bar)Then Begin
      MCloseTo(0);
      GPopup:=-(100+K);
      Exit;
     End;
    End;
   End;
   evDown,evUp:Begin
    Found:=False;
    For L:=MDepth downto 1 do If Not Found Then Begin
     I:=MItemAt(L,E.X,E.Y);
     If I>0 Then Begin
      Found:=True;
      If(E.What=evUp)or(MItems^[MItem(MLv[L].M,I)].Sub<>0)Then Begin
       If(MItems^[MItem(MLv[L].M,I)].Sub<>0)and(L<MDepth)and(MLv[L].Sel=I)Then
        { Sous-menu deja ouvert }
       Else Begin
        P:=Activate(L,I);
        If P>0 Then Begin
         MCloseTo(0);
         GPopup:=P;
         Exit;
        End;
       End;
      End;
     End;
    End;
    If Not Found and(E.What=evDown)Then Begin
     K:=GMenuBarAt(E.X,E.Y);
     MCloseTo(0);
     If(Bar>0)and(K=Bar)Then GPopup:=0 Else
     If(Bar>0)and(K>0)Then GPopup:=-(100+K);
     Exit;
    End;
   End;
   evKey:Begin
    L:=MDepth;
    Case E.Key of
     kbClosed:Begin
      MCloseTo(0);
      Exit;
     End;
     kbUp:MMove(L,-1);
     kbDown:MMove(L,1);
     kbHome:Begin
      MLv[L].Sel:=0;
      MMove(L,1);
     End;
     kbEnd:Begin
      MLv[L].Sel:=MCount[MLv[L].M]+1;
      MMove(L,-1);
     End;
     kbRight:Begin
      If(MLv[L].Sel>0)and(MItems^[MItem(MLv[L].M,MLv[L].Sel)].Sub<>0)Then Begin
       MOpenSub(L);
       If MDepth>L Then MMove(MDepth,1);
      End
       Else
      If Bar>0 Then Begin
       MCloseTo(0);
       GPopup:=-2;
       Exit;
      End;
     End;
     kbLeft:Begin
      If L>1 Then MCloseTo(L-1) Else
      If Bar>0 Then Begin
       MCloseTo(0);
       GPopup:=-1;
       Exit;
      End;
     End;
     kbEsc,kbF10,kbF12:Begin
      If(L>1)and(E.Key=kbEsc)Then MCloseTo(L-1)
       Else
      Begin
       MCloseTo(0);
       Exit;
      End;
     End;
     kbEnter,32:If MLv[L].Sel>0 Then Begin
      P:=Activate(L,MLv[L].Sel);
      If P>0 Then Begin
       MCloseTo(0);
       GPopup:=P;
       Exit;
      End;
     End;
     Else If(E.Key>32)and(E.Key<256)Then Begin
       { Premiere lettre d'un element }
      C:=UpCase(Chr(E.Key));
      For I:=1 to MCount[MLv[L].M]do Begin
       P:=MItem(MLv[L].M,I);
       If(MItems^[P].Text<>'')and(UpCase(MItems^[P].Text[1])=C)and MEnabled(MLv[L].M,I)Then Begin
        MSetSel(L,I);
        P:=Activate(L,I);
        If P>0 Then Begin
         MCloseTo(0);
         GPopup:=P;
         Exit;
        End;
        Break;
       End;
      End;
     End;
    End;
   End;
  End;
 Until False;
End;

{ --- Barre de menus -------------------------------------------------- }

Procedure GDrawMenuBar(Active:Integer;Enabled:Boolean);
Var
 I:Integer;
 C:Byte;
Begin
 GuBegin;
 GuBar(0,0,GuW-1,15,ucLight);
 GuLine(0,15,GuW-1,15,ucDark);
 For I:=1 to BarN do Begin
  If I=Active Then Begin
   GuBar(BarX[I],1,BarX[I+1]-2,14,ucBlue);
   C:=ucWhite;
  End
   Else
  If Enabled Then C:=ucBlack
             Else C:=ucDark;
  GuText(BarX[I]+6,4,Fr(BarTitle[I]),C);
 End;
 GuEnd;
End;

 { Ouvre les menus de la barre a partir du menu Start }
Function GMenuBarRun(Start:Integer):Word;
Var
 I:Integer;
 R:LongInt;
Begin
 GMenuBarRun:=0;
 I:=Start;
 Repeat
  GDrawMenuBar(I,True);
  R:=GPopup(BarMenu[I],BarX[I],16,I);
  If R>0 Then Begin
   GDrawMenuBar(0,True);
   GMenuBarRun:=R;
   Exit;
  End;
  If R=0 Then Begin
   GDrawMenuBar(0,True);
   Exit;
  End;
  If R=-1 Then Begin
   Dec(I);
   If I<1 Then I:=BarN;
  End
   Else
  If R=-2 Then Begin
   Inc(I);
   If I>BarN Then I:=1;
  End
   Else
  I:=-R-100;
 Until False;
End;

Procedure MBarAdd(Const Title:String;M:Integer);
Begin
 Inc(BarN);
 BarTitle[BarN]:=Title;
 BarMenu[BarN]:=M;
 If BarN=1 Then BarX[1]:=4;
 BarX[BarN+1]:=BarX[BarN]+Length(Fr(Title))*8+12;
End;

 { Construction de tous les menus fixes }
Procedure GBuildMenus;
Var
 mSamp,mCtl,mCfg,mTim,mAss,mExt,mLst,mTpl,mWrapC,
 mF,mE,mS,mR,mRes,mO,mT,mH,I:Integer;

 Procedure AddTpl(M,A,B:Integer;Base:Word);
 Var
  J:Integer;
 Begin
  For J:=A to B do MAdd(M,TplText[J],'',Base+J);
 End;

Begin
 New(MItems);
 MenuN:=0;
 MItemN:=0;
 BarN:=0;
  { Sous-menus Ajouter }
 mSamp:=MNew;
 AddTpl(mSamp,2,7,cmAdd);
 mCtl:=MNew;
 AddTpl(mCtl,8,13,cmAdd);
 mCfg:=MNew;
 AddTpl(mCfg,14,18,cmAdd);
 mTim:=MNew;
 AddTpl(mTim,19,22,cmAdd);
 mAss:=MNew;
 AddTpl(mAss,23,29,cmAdd);
 mExt:=MNew;
 AddTpl(mExt,30,33,cmAdd);
 mLst:=MNew;
 AddTpl(mLst,34,39,cmAdd);
 mnAdd:=MNew;
 MAdd(mnAdd,TplText[1],'',cmAdd+1);
 MSep(mnAdd);
 MSub(mnAdd,'E~chantillonneurs',mSamp);
 MSub(mnAdd,'Contro^leurs logiques',mCtl);
 MSub(mnAdd,'E~le~ments de configuration',mCfg);
 MSub(mnAdd,'Minuteries',mTim);
 MSub(mnAdd,'Assertions',mAss);
 MSub(mnAdd,'Extracteurs (post-traitements)',mExt);
 MSub(mnAdd,'Re~cepteurs',mLst);
 mWrapC:=MNew;
 AddTpl(mWrapC,8,13,cmWrap);
 mnWrap:=mWrapC;
  { Modeles }
 mTpl:=MNew;
 MAdd(mTpl,'Plan vide','',cmTpl);
 MAdd(mTpl,'Test simple d''une URL','',cmTpl+1);
 MAdd(mTpl,'Test d''un site Web (plusieurs pages)','',cmTpl+2);
 MAdd(mTpl,'Test d''une API REST (jeton JSON)','',cmTpl+3);
 MAdd(mTpl,'Plan d''exemple comple`te','',cmTpl+4);
  { Fichiers recents (contenu mis a jour dynamiquement) }
 mnRecent:=MNew;
 For I:=1 to 6 do MAdd(mnRecent,'','',cmRecent+I-1);
 MCount[mnRecent]:=0;
  { Fichier }
 mF:=MNew;
 MAdd(mF,'Nouveau','Ctrl+N',cmNew);
 MSub(mF,'Mode`les',mTpl);
 MAdd(mF,'Ouvrir...','Ctrl+O',cmOpen);
 MSub(mF,'Fichiers re~cents',mnRecent);
 MAdd(mF,'Fusionner...','',cmMerge);
 MAdd(mF,'Recharger','',cmReload);
 MSep(mF);
 MAdd(mF,'Enregistrer','Ctrl+S',cmSave);
 MAdd(mF,'Enregistrer sous...','',cmSaveAs);
 MAdd(mF,'Exporter au format JMeter (.jmx)...','',cmExportJmx);
 MSep(mF);
 MAdd(mF,'Afficher le plan (texte)','Ctrl+P',cmPlanText);
 MSep(mF);
 MAdd(mF,'Quitter','Ctrl+Q',cmQuit);
 mnFile:=mF;
  { Edition }
 mE:=MNew;
 MAdd(mE,'Annuler','Ctrl+Z',cmUndo);
 MAdd(mE,'Re~tablir','Ctrl+Y',cmRedo);
 MSep(mE);
 MAdd(mE,'Couper','Ctrl+X',cmCut);
 MAdd(mE,'Copier','Ctrl+C',cmCopy);
 MAdd(mE,'Coller','Ctrl+V',cmPaste);
 MAdd(mE,'Dupliquer','Ctrl+D',cmDup);
 MAdd(mE,'Supprimer','Suppr',cmDelete);
 MSep(mE);
 MSub(mE,'Ajouter',mnAdd);
 MSub(mE,'Inse~rer comme parent',mnWrap);
 MAdd(mE,'Renommer','F2',cmRename);
 MAdd(mE,'Activer / de~sactiver','Ctrl+T',cmToggle);
 MSep(mE);
 MAdd(mE,'Monter','Ctrl+Haut',cmMoveUp);
 MAdd(mE,'Descendre','Ctrl+Bas',cmMoveDown);
 MAdd(mE,'Tout de~plier','',cmExpandAll);
 MAdd(mE,'Tout replier','',cmCollapseAll);
  { Rechercher }
 mS:=MNew;
 MAdd(mS,'Rechercher...','Ctrl+F',cmFind);
 MAdd(mS,'Suivant','F3',cmFindNext);
 MAdd(mS,'Remplacer...','Ctrl+H',cmReplace);
 MSep(mS);
 MAdd(mS,'Effacer la recherche','',cmClearFind);
  { Execution }
 mR:=MNew;
 MAdd(mR,'De~marrer','Ctrl+R',cmStart);
 MAdd(mR,'De~marrer sans pauses','F6',cmStartNoPause);
 MAdd(mR,'Valider (1 unite~, 1 ite~ration)','F7',cmValidate);
 MAdd(mR,'De~marrer le groupe se~lectionne~','',cmStartGroup);
 MSep(mR);
 MAdd(mR,'Arre^ter','E~chap',cmStop);
 MAdd(mR,'Arre^t imme~diat','',cmShutdown);
 MSep(mR);
 MAdd(mR,'Effacer les re~sultats','Ctrl+E',cmClear);
 MAdd(mR,'Parame`tres d''exe~cution...','',cmOverrides);
 MAdd(mR,'Ve~rifier le plan','',cmCheckPlan);
  { Resultats }
 mRes:=MNew;
 MAdd(mRes,'Graphiques (plein e~cran)','Ctrl+G',cmCharts);
 MAdd(mRes,'Rapport de synthe`se (texte)','',cmTextReport);
 MAdd(mRes,'Journal d''exe~cution','Ctrl+L',cmLog);
 MSep(mRes);
 MAdd(mRes,'Ge~ne~rer le tableau de bord HTML...','',cmHtml);
 MAdd(mRes,'Exporter le rapport agre~ge~ (CSV)...','',cmExportCsv);
 MAdd(mRes,'Charger un fichier de re~sultats (JTL)...','',cmLoadJtl);
  { Options }
 mO:=MNew;
 MAdd(mO,'Pre~fe~rences...','',cmPrefs);
 MSep(mO);
 MAdd(mO,'Barre d''outils','',cmOptToolbar);
 MAdd(mO,'Ouvrir le rapport HTML apre`s le test','',cmOptOpenHtml);
 MAdd(mO,'Conserver le corps des re~ponses','',cmOptKeepBody);
 MAdd(mO,'Confirmer les suppressions','',cmOptConfirm);
  { Outils }
 mT:=MNew;
 MAdd(mT,'Assistant de fonctions...','',cmFunctions);
 MAdd(mT,'Assistant de test d''URL...','',cmWizard);
 MAdd(mT,'Plan d''exemple comple`te','',cmSamplePlan);
 MSep(mT);
 MAdd(mT,'Exporter au format JMeter (.jmx)...','',cmExportJmx);
  { Aide }
 mH:=MNew;
 MAdd(mH,'Aide','F1',cmHelp);
 MAdd(mH,'Raccourcis clavier','',cmKeys);
 MAdd(mH,'Options de la ligne de commande','',cmCmdLine);
 MSep(mH);
 MAdd(mH,'Site Web de PMETER','',cmWeb);
 MAdd(mH,'A` propos de PMETER...','',cmAbout);
 MBarAdd('Fichier',mF);
 MBarAdd('E~dition',mE);
 MBarAdd('Rechercher',mS);
 MBarAdd('Exe~cution',mR);
 MBarAdd('Re~sultats',mRes);
 MBarAdd('Options',mO);
 MBarAdd('Outils',mT);
 MBarAdd('Aide',mH);
  { Fonctions (insertion dans un champ) }
 mnFunc:=MNew;
 For I:=1 to MaxFuncs do MAdd(mnFunc,FuncText[I],'',cmFunc+I);
  { Zone des menus dynamiques }
 MDynBase:=MItemN;
 mnCtx:=MenuN+1;
 MenuN:=mnCtx;
 MFirst[mnCtx]:=MItemN+1;
 MCount[mnCtx]:=0;
End;

{ -------------------------------------------------------------------
  Interface graphique : formulaires (panneau des proprietes et boites
  de dialogue). Les valeurs sont lues et ecrites directement dans les
  proprietes d'un noeud de l'arbre.
  ------------------------------------------------------------------- }

Const
 fkText=1;
 fkNum=2;
 fkCheck=3;
 fkCombo=4;
 fkMemo=5;
 fkFile=6;
 fkNote=7;
 fkButton=8;
 fkInf=9;          { Case "Infini" (LOOPS/COUNT) }
 MaxFields=24;
 MaxMemo=250;
 frNone=0;         { Resultats de GFormKey / GFormMouse }
 frDone=1;
 frAccept=2;
 frCmd=10000;      { frCmd + commande d'un bouton }

Type
 TNoteLines=Array[0..15] of String[100];
 TField=Record
  Kind:Byte;
  Lbl:String[60];
  Key:String[16];
  Opts:String;
  X,Y,W,H:Integer;
 End;
 PForm=^TForm;
 TForm=Record
  Node:PGNode;
  N:Integer;
  F:Array[1..MaxFields] of TField;
  Focus:Integer;
  X1,Y1,X2,Y2:Integer;
  LW:Integer;
  Bottom:Integer;
 End;

Var
 PanelForm,DlgForm:PForm;
 EdForm:PForm;
 EdIdx:Integer;
 EdBuf:String;
 EdPos,EdOfs,EdAnc:Integer;
 MemoL:Array[1..MaxMemo] of PStr;
 MemoN,MRow,MCol,MTop,MSelA,MSelB:Integer;
 GListCur:Integer;

Procedure GBeforeChange(F:PForm);Forward;
Procedure GAfterChange(F:PForm;I:Integer);Forward;
Function GFileDialog(Const Title,Filter:String;Save:Boolean;Var Name:String):Boolean;Forward;

Procedure GFormReset(F:PForm;Node:PGNode);
Begin
 F^.Node:=Node;
 F^.N:=0;
 F^.Focus:=0;
 F^.Bottom:=0;
End;

Procedure GAddField(F:PForm;Kind:Byte;Const Lbl,Key,Opts:String);
Begin
 If F^.N>=MaxFields Then Exit;
 Inc(F^.N);
 F^.F[F^.N].Kind:=Kind;
 F^.F[F^.N].Lbl:=Lbl;
 F^.F[F^.N].Key:=Key;
 F^.F[F^.N].Opts:=Opts;
End;

Function ComboVal(Const Opts:String;I:Integer):String;
Var
 A,B:String;
Begin
 If SplitAt(FieldOf(Opts,'|',I),'=',A,B)Then ComboVal:=A
                                        Else ComboVal:=FieldOf(Opts,'|',I);
End;

Function ComboLbl(Const Opts:String;I:Integer):String;
Var
 A,B:String;
Begin
 If SplitAt(FieldOf(Opts,'|',I),'=',A,B)Then ComboLbl:=B
                                        Else ComboLbl:=FieldOf(Opts,'|',I);
End;

Function ComboIndex(Const Opts,V:String):Integer;
Var
 I:Integer;
Begin
 ComboIndex:=0;
 For I:=1 to FieldCount(Opts,'|')do If UpStr(ComboVal(Opts,I))=UpStr(V)Then Begin
  ComboIndex:=I;
  Exit;
 End;
End;

Function FIsInf(Const V:String):Boolean;
Var
 A:String;
Begin
 A:=UpStr(Trim(V));
 FIsInf:=(A='INFINITE')or(A='FOREVER')or(A='-1');
End;

Function FChecked(F:PForm;I:Integer):Boolean;
Var
 V:String;
Begin
 V:=GGet(F^.Node,F^.F[I].Key);
 If F^.F[I].Kind=fkInf Then FChecked:=FIsInf(V) Else
 If V=''Then FChecked:=F^.F[I].Opts='1'
        Else FChecked:=StrToBool(V,F^.F[I].Opts='1');
End;

Function FFocusable(F:PForm;I:Integer):Boolean;
Begin
 FFocusable:=F^.F[I].Kind<>fkNote;
End;

Function FIsEdit(F:PForm;I:Integer):Boolean;
Begin
 FIsEdit:=F^.F[I].Kind in[fkText,fkNum,fkFile];
End;

 { Nombre de lignes d'une note une fois coupee a la largeur W }
Function NoteLines(Const S:String;W:Integer;Var Lines:TNoteLines):Integer;
Var
 N,C,P:Integer;
 T:String;
Begin
 N:=0;
 C:=W div 8;
 If C<10 Then C:=10;
 T:=S;
 While(T<>'')and(N<=15)do Begin
  P:=Pos('|',T);
  If(P>0)and(P<=C+1)Then Begin
   Lines[N]:=Copy(T,1,P-1);
   Delete(T,1,P);
  End
   Else
  If Length(T)<=C Then Begin
   Lines[N]:=T;
   T:='';
  End
   Else
  Begin
   P:=C;
   While(P>1)and(T[P]<>' ')do Dec(P);
   If P<=1 Then P:=C;
   Lines[N]:=Copy(T,1,P);
   Delete(T,1,P);
  End;
  Inc(N);
 End;
 NoteLines:=N;
End;

Procedure GFormLayout(F:PForm;X1,Y1,X2,Y2:Integer);
Var
 I,CY,L,BX,Rows,Pass,Over:Integer;
 Lines:TNoteLines;
 PrevBtn,CkLeft:Boolean;
Begin
 F^.X1:=X1;
 F^.Y1:=Y1;
 F^.X2:=X2;
 F^.Y2:=Y2;
 L:=0;
 For I:=1 to F^.N do If F^.F[I].Kind in[fkText,fkNum,fkCombo,fkMemo,fkFile]Then
  If Length(Fr(F^.F[I].Lbl))>L Then L:=Length(Fr(F^.F[I].Lbl));
 F^.LW:=L*8;
 If F^.LW>(X2-X1)*11 div 20 Then F^.LW:=(X2-X1)*11 div 20;
 If F^.LW>X2-X1-176 Then F^.LW:=X2-X1-176;
  { Cases a cocher alignees sur les champs, ou toutes a gauche si l'une
    d'elles ne tient pas dans la colonne des champs }
 CkLeft:=False;
 For I:=1 to F^.N do If F^.F[I].Kind in[fkCheck,fkInf]Then
  If X1+F^.LW+12+Length(Fr(F^.F[I].Lbl))*8+24>X2-8 Then CkLeft:=True;
 If F^.LW<40 Then F^.LW:=40;
 Over:=0;
 For Pass:=1 to 2 do Begin
  CY:=Y1+6;
  BX:=0;
  PrevBtn:=False;
  For I:=1 to F^.N do With F^.F[I] do Begin
   If(Kind<>fkButton)and PrevBtn Then Begin
    Inc(CY,26);
    PrevBtn:=False;
   End;
   Case Kind of
    fkNote:Begin
     X:=X1+8;
     W:=X2-X1-16;
     H:=NoteLines(Fr(Opts),W,Lines)*11;
    End;
    fkCheck,fkInf:Begin
     If CkLeft Then X:=X1+8
               Else X:=X1+F^.LW+12;
     W:=X2-8-X;
     H:=12;
    End;
    fkButton:Begin
     W:=Length(Fr(Lbl))*8+20;
     H:=20;
     If PrevBtn and(BX+W<X2-4)Then X:=BX
                              Else Begin
      If PrevBtn Then Inc(CY,26);
      X:=X1+8;
     End;
     BX:=X+W+8;
     PrevBtn:=True;
    End;
    fkMemo:Begin
     Rows:=StrToLong(Opts,4);
     If(Pass=2)and(Over>0)Then Begin
      Rows:=Rows-(Over+11)div 12;
      If Rows<2 Then Rows:=2;
     End;
     X:=X1+F^.LW+12;
     W:=X2-8-X;
     H:=Rows*12+4;
    End;
    Else Begin
     X:=X1+F^.LW+12;
     W:=X2-8-X;
     If Kind=fkFile Then Dec(W,26);
     If(Kind=fkCombo)and(W>320)Then W:=320;
     H:=16;
    End;
   End;
   F^.F[I].Y:=CY;
   If Kind<>fkButton Then Inc(CY,H+6);
  End;
  If PrevBtn Then Inc(CY,26);
  F^.Bottom:=CY;
  Over:=CY-Y2;
  If Over<=0 Then Break;
 End;
End;

{ --- Valeurs ---------------------------------------------------------- }

Function FValue(F:PForm;I:Integer):String;
Begin
 FValue:=GGet(F^.Node,F^.F[I].Key);
End;

Procedure FSetValue(F:PForm;I:Integer;Const V:String);
Begin
 If GHas(F^.Node,F^.F[I].Key)and(FValue(F,I)=V)Then Exit;
 GBeforeChange(F);
 GSet(F^.Node,F^.F[I].Key,V);
 GAfterChange(F,I);
End;

 { Ligne N (1..) d'un champ multiligne lu dans le noeud }
Function FMemoLine(F:PForm;I,N:Integer):String;
Var
 P:PItem;
 C:Integer;
Begin
 FMemoLine:='';
 C:=0;
 P:=F^.Node^.Props;
 While P<>NIL do Begin
  If PS(P^.A)=F^.F[I].Key Then Begin
   Inc(C);
   If C=N Then Begin
    If P^.Off Then FMemoLine:='-'+PS(P^.B)
              Else FMemoLine:=PS(P^.B);
    Exit;
   End;
  End;
  P:=P^.Next;
 End;
End;

Procedure MemoFree;
Var
 I:Integer;
Begin
 For I:=1 to MemoN do FreePStr(MemoL[I]);
 MemoN:=0;
End;

Procedure MemoLoad(F:PForm;I:Integer);
Var
 P:PItem;
Begin
 MemoFree;
 P:=F^.Node^.Props;
 While(P<>NIL)and(MemoN<MaxMemo)do Begin
  If PS(P^.A)=F^.F[I].Key Then Begin
   Inc(MemoN);
   If P^.Off Then MemoL[MemoN]:=NewPStr('-'+PS(P^.B))
             Else MemoL[MemoN]:=NewPStr(PS(P^.B));
  End;
  P:=P^.Next;
 End;
 If MemoN=0 Then Begin
  MemoN:=1;
  MemoL[1]:=NewPStr('');
 End;
 MRow:=1;
 MCol:=0;
 MTop:=1;
 MSelA:=0;
 MSelB:=0;
End;

Procedure MemoStore(F:PForm;I:Integer);
Var
 J:Integer;
 S:String;
Begin
 GBeforeChange(F);
 GDelKey(F^.Node,F^.F[I].Key);
 For J:=1 to MemoN do Begin
  S:=PS(MemoL[J]);
  If Trim(S)<>''Then Begin
   If S[1]='-'Then GAddProp(F^.Node,F^.F[I].Key,Copy(S,2,255),True)
              Else GAddProp(F^.Node,F^.F[I].Key,S,False);
  End;
 End;
 GAfterChange(F,I);
End;

{ --- Dessin ----------------------------------------------------------- }

Function MemoRows(F:PForm;I:Integer):Integer;
Begin
 MemoRows:=(F^.F[I].H-4)div 12;
End;

Function FMemoCount(F:PForm;I:Integer):Integer;
Begin
 If(EdForm=F)and(EdIdx=I)Then FMemoCount:=MemoN
                         Else FMemoCount:=GCountKey(F^.Node,F^.F[I].Key);
End;

Procedure GFieldDraw(F:PForm;I:Integer);
Var
 S,T:String;
 Foc:Boolean;
 C:Byte;
 J,K,N,R,A,B,VC,MW:Integer;
 Lines:TNoteLines;
Begin
 GuBegin;
 Foc:=(F^.Focus=I)and(EdForm=F);
 With F^.F[I] do Begin
  If Kind in[fkText,fkNum,fkCombo,fkMemo,fkFile]Then Begin
   GuBar(F^.X1+4,Y,X-2,Y+H,ucLight);
   GuTextFit(F^.X1+8,Y+4,F^.LW+2,Fr(Lbl),ucBlack);
  End;
  Case Kind of
   fkNote:Begin
    GuBar(X,Y,X+W,Y+H,ucLight);
    N:=NoteLines(Fr(Opts),W,Lines);
    For J:=0 to N-1 do GuText(X,Y+J*11+1,Lines[J],ucBlue);
   End;
   fkCheck,fkInf:Begin
    GuBar(X-2,Y-2,X+W,Y+H+1,ucLight);
    GuCheckBox(X,Y+1,FChecked(F,I),True);
    GuTextFit(X+16,Y+2,W-18,Fr(Lbl),ucBlack);
    If Foc Then Begin
     SetLineStyle(DottedLn,0,NormWidth);
     GuRect(X+13,Y-1,X+18+Length(Fr(Lbl))*8,Y+11,ucBlack);
     SetLineStyle(SolidLn,0,NormWidth);
    End;
   End;
   fkButton:Begin
    GuButton(X,Y,X+W,Y+H,Fr(Lbl),False,True);
    If Foc Then Begin
     SetLineStyle(DottedLn,0,NormWidth);
     GuRect(X+3,Y+3,X+W-3,Y+H-3,ucBlack);
     SetLineStyle(SolidLn,0,NormWidth);
    End;
   End;
   fkCombo:Begin
    GuField(X,Y,X+W,Y+H,ucWhite);
    K:=ComboIndex(Opts,FValue(F,I));
    If K=0 Then Begin
     If FValue(F,I)=''Then K:=1;
    End;
    If K>0 Then S:=Fr(ComboLbl(Opts,K))
           Else S:=FValue(F,I);
    If Foc Then Begin
     GuBar(X+2,Y+2,X+W-18,Y+H-2,ucBlue);
     GuTextFit(X+4,Y+4,W-24,S,ucWhite);
    End
     Else
    GuTextFit(X+4,Y+4,W-24,S,ucBlack);
    GuButton(X+W-15,Y,X+W,Y+H,'',False,True);
    GuArrow(X+W-7,Y+8,0,ucBlack);
   End;
   fkText,fkNum,fkFile:Begin
    GuField(X,Y,X+W,Y+H,ucWhite);
    VC:=(W-6)div 8;
    If Foc Then S:=EdBuf
           Else S:=FValue(F,I);
    If Foc Then Begin
     If(EdAnc>=0)and(EdAnc<>EdPos)Then Begin
      A:=MinL(EdAnc,EdPos)-EdOfs;
      B:=MaxL(EdAnc,EdPos)-EdOfs;
      If A<0 Then A:=0;
      If B>VC Then B:=VC;
      If B>A Then GuBar(X+3+A*8,Y+2,X+2+B*8,Y+H-2,ucLCyan);
     End;
     GuText(X+3,Y+4,Copy(S,EdOfs+1,VC),ucBlack);
     GuLine(X+3+(EdPos-EdOfs)*8,Y+2,X+3+(EdPos-EdOfs)*8,Y+H-2,ucBlack);
    End
     Else
    GuText(X+3,Y+4,Copy(S,1,VC),ucBlack);
    If Kind=fkFile Then Begin
     GuButton(X+W+4,Y-1,X+W+24,Y+H+1,'...',False,True);
    End;
   End;
   fkMemo:Begin
    GuField(X,Y,X+W,Y+H,ucWhite);
    R:=MemoRows(F,I);
    N:=FMemoCount(F,I);
    MW:=W;
    If N>R Then Dec(MW,12);
    VC:=(MW-6)div 8;
    If Not Foc Then Begin
     For J:=1 to MinL(N,R)do Begin
      T:=FMemoLine(F,I,J);
      If(T<>'')and(T[1]='-')Then C:=ucDark
                            Else C:=ucBlack;
      GuText(X+3,Y+3+(J-1)*12,Copy(T,1,VC),C);
     End;
     If N>R Then GuScrollBar(X+MW,Y,X+W,Y+H,0,R,N);
    End
     Else
    Begin
     For J:=MTop to MinL(MemoN,MTop+R-1)do Begin
      T:=PS(MemoL[J]);
      K:=Y+3+(J-MTop)*12;
      If(MSelA>0)and(J>=MinL(MSelA,MSelB))and(J<=MaxL(MSelA,MSelB))Then Begin
       GuBar(X+2,K-1,X+MW-2,K+9,ucBlue);
       C:=ucWhite;
      End
       Else
      If(T<>'')and(T[1]='-')Then C:=ucDark
                            Else C:=ucBlack;
      A:=0;
      If MCol>VC-1 Then A:=MCol-VC+1;
      If J=MRow Then GuText(X+3,K,Copy(T,A+1,VC),C)
                Else GuText(X+3,K,Copy(T,1,VC),C);
      If J=MRow Then GuLine(X+3+(MCol-A)*8,K-1,X+3+(MCol-A)*8,K+9,ucBlack);
     End;
     If MemoN>R Then GuScrollBar(X+MW,Y,X+W,Y+H,MTop-1,R,MemoN);
    End;
   End;
  End;
 End;
 GuEnd;
End;

Procedure GFormDraw(F:PForm);
Var
 I:Integer;
Begin
 GuBegin;
 For I:=1 to F^.N do GFieldDraw(F,I);
 GuEnd;
End;

{ --- Focus ------------------------------------------------------------ }

Procedure EdEnsure;
Var
 VC:Integer;
Begin
 If(EdForm=NIL)or(EdIdx<1)Then Exit;
 VC:=(EdForm^.F[EdIdx].W-6)div 8;
 If VC<1 Then VC:=1;
 If EdPos<0 Then EdPos:=0;
 If EdPos>Length(EdBuf)Then EdPos:=Length(EdBuf);
 If EdPos<EdOfs Then EdOfs:=EdPos;
 If EdPos>EdOfs+VC-1 Then EdOfs:=EdPos-VC+1;
 If EdOfs<0 Then EdOfs:=0;
End;

Procedure GFormFocus(F:PForm;I:Integer);
Var
 Old:Integer;
Begin
 Old:=F^.Focus;
 If(EdForm=F)and(Old=I)Then Exit;
 F^.Focus:=I;
 EdForm:=F;
 EdIdx:=I;
 EdAnc:=-1;
 If(I>0)and FIsEdit(F,I)Then Begin
  EdBuf:=FValue(F,I);
  EdPos:=Length(EdBuf);
  EdOfs:=0;
  EdEnsure;
 End;
 If(I>0)and(F^.F[I].Kind=fkMemo)Then MemoLoad(F,I);
 If(Old>0)and(Old<=F^.N)Then GFieldDraw(F,Old);
 If I>0 Then GFieldDraw(F,I);
End;

 { Retire le focus du formulaire }
Procedure GFormBlur(F:PForm);
Var
 Old:Integer;
Begin
 Old:=F^.Focus;
 F^.Focus:=0;
 If EdForm=F Then Begin
  EdForm:=NIL;
  EdIdx:=0;
 End;
 If(Old>0)and(Old<=F^.N)Then GFieldDraw(F,Old);
End;

 { Champ suivant (Dir = 1) ou precedent (Dir = -1). Retourne False
   lorsque l'on sort du formulaire. }
Function GFormNext(F:PForm;Dir:Integer):Boolean;
Var
 I:Integer;
Begin
 GFormNext:=False;
 I:=F^.Focus;
 If(I=0)and(Dir<0)Then I:=F^.N+1;
 Repeat
  Inc(I,Dir);
  If(I<1)or(I>F^.N)Then Exit;
 Until FFocusable(F,I);
 GFormFocus(F,I);
 GFormNext:=True;
End;

{ --- Edition ---------------------------------------------------------- }

Procedure EdCommit;
Begin
 If(EdForm=NIL)or(EdIdx<1)Then Exit;
 If FIsEdit(EdForm,EdIdx)Then FSetValue(EdForm,EdIdx,EdBuf);
End;

Function EdSelText:String;
Begin
 If(EdAnc<0)or(EdAnc=EdPos)Then EdSelText:=''
  Else EdSelText:=Copy(EdBuf,MinL(EdAnc,EdPos)+1,Abs(EdAnc-EdPos));
End;

Procedure EdDelSel;
Var
 A:Integer;
Begin
 If(EdAnc<0)or(EdAnc=EdPos)Then Begin
  EdAnc:=-1;
  Exit;
 End;
 A:=MinL(EdAnc,EdPos);
 Delete(EdBuf,A+1,Abs(EdAnc-EdPos));
 EdPos:=A;
 EdAnc:=-1;
End;

Procedure EdInsert(Const S:String);
Var
 T,U:String;
 I:Integer;
Begin
 EdDelSel;
 T:='';
 For I:=1 to Length(S)do If S[I]>=' 'Then T:=T+S[I];
 If(EdForm<>NIL)and(EdForm^.F[EdIdx].Kind=fkNum)Then Begin
  U:=T;
  T:='';
  For I:=1 to Length(U)do If U[I]in['0'..'9','-','.']Then T:=T+U[I];
 End;
 If Length(EdBuf)+Length(T)>255 Then T:=Copy(T,1,255-Length(EdBuf));
 Insert(T,EdBuf,EdPos+1);
 Inc(EdPos,Length(T));
End;

 { Memo : insertion de texte a la position du curseur }
Procedure MemoSetLine(N:Integer;Const S:String);
Begin
 SetPStr(MemoL[N],S);
 If MemoL[N]=NIL Then MemoL[N]:=NewPStr('');
End;

Procedure MemoInsertLine(At:Integer;Const S:String);
Var
 J:Integer;
Begin
 If MemoN>=MaxMemo Then Exit;
 For J:=MemoN downto At do MemoL[J+1]:=MemoL[J];
 MemoL[At]:=NewPStr(S);
 Inc(MemoN);
End;

Procedure MemoDeleteLine(At:Integer);
Var
 J:Integer;
Begin
 If(At<1)or(At>MemoN)Then Exit;
 FreePStr(MemoL[At]);
 For J:=At to MemoN-1 do MemoL[J]:=MemoL[J+1];
 Dec(MemoN);
 If MemoN=0 Then Begin
  MemoN:=1;
  MemoL[1]:=NewPStr('');
 End;
 If MRow>MemoN Then MRow:=MemoN;
End;

Procedure MemoEnsure(F:PForm;I:Integer);
Var
 R:Integer;
Begin
 R:=MemoRows(F,I);
 If MRow<1 Then MRow:=1;
 If MRow>MemoN Then MRow:=MemoN;
 If MCol>Length(PS(MemoL[MRow]))Then MCol:=Length(PS(MemoL[MRow]));
 If MCol<0 Then MCol:=0;
 If MRow<MTop Then MTop:=MRow;
 If MRow>MTop+R-1 Then MTop:=MRow-R+1;
 If MTop<1 Then MTop:=1;
End;

Procedure MemoCopySel(Cut:Boolean);
Var
 L:PItem;
 A,B,J:Integer;
Begin
 If MSelA>0 Then Begin
  A:=MinL(MSelA,MSelB);
  B:=MaxL(MSelA,MSelB);
 End
  Else
 Begin
  A:=MRow;
  B:=MRow;
 End;
 L:=NIL;
 For J:=A to B do AddItem(L,0,PS(MemoL[J]),'','','',0);
 ClipSetLines(L);
 FreeItems(L);
 If Cut Then Begin
  For J:=B downto A do MemoDeleteLine(J);
  MRow:=A;
  MCol:=0;
  MSelA:=0;
 End;
End;

Procedure MemoPaste;
Var
 P:PItem;
 S,T:String;
 N:Integer;
Begin
 ClipRefresh;
 If GuClip=NIL Then Exit;
 MSelA:=0;
 If GuClip^.Next=NIL Then Begin
  S:=PS(MemoL[MRow]);
  T:=PS(GuClip^.A);
  If Length(S)+Length(T)>255 Then T:=Copy(T,1,255-Length(S));
  Insert(T,S,MCol+1);
  MemoSetLine(MRow,S);
  Inc(MCol,Length(T));
  Exit;
 End;
 If(MCol=0)or(PS(MemoL[MRow])='')Then N:=MRow
                                 Else N:=MRow+1;
 If(PS(MemoL[MRow])='')Then MemoDeleteLine(MRow);
 P:=GuClip;
 While P<>NIL do Begin
  MemoInsertLine(N,PS(P^.A));
  Inc(N);
  P:=P^.Next;
 End;
 MRow:=N-1;
 If MRow<1 Then MRow:=1;
 MCol:=Length(PS(MemoL[MRow]));
End;

Function MemoKey(F:PForm;I:Integer;K:Word;Sh:Byte):Integer;
Var
 S,T:String;
 Changed:Boolean;
 R:Integer;
Begin
 MemoKey:=frDone;
 Changed:=False;
 R:=MemoRows(F,I);
 S:=PS(MemoL[MRow]);
 If(Sh and ssShift)<>0 Then Begin
  If(K=kbUp)or(K=kbDown)Then Begin
   If MSelA=0 Then Begin
    MSelA:=MRow;
    MSelB:=MRow;
   End;
   If K=kbUp Then Dec(MRow)
             Else Inc(MRow);
   MemoEnsure(F,I);
   MSelB:=MRow;
   GFieldDraw(F,I);
   Exit;
  End;
 End;
 Case K of
  kbUp:Dec(MRow);
  kbDown:Inc(MRow);
  kbLeft:If MCol>0 Then Dec(MCol)
          Else If MRow>1 Then Begin
           Dec(MRow);
           MCol:=255;
          End;
  kbRight:If MCol<Length(S)Then Inc(MCol)
           Else If MRow<MemoN Then Begin
            Inc(MRow);
            MCol:=0;
           End;
  kbHome:MCol:=0;
  kbEnd:MCol:=Length(S);
  kbPgUp:Dec(MRow,R-1);
  kbPgDn:Inc(MRow,R-1);
  kbCtrlHome:Begin
   MRow:=1;
   MCol:=0;
  End;
  kbCtrlEnd:Begin
   MRow:=MemoN;
   MCol:=255;
  End;
  kbEnter:Begin
   MemoSetLine(MRow,Copy(S,1,MCol));
   MemoInsertLine(MRow+1,Copy(S,MCol+1,255));
   Inc(MRow);
   MCol:=0;
   Changed:=True;
  End;
  kbBack:Begin
   If MSelA>0 Then Begin
    MemoCopySel(True);
    ClipRefresh;
   End
    Else
   If MCol>0 Then Begin
    Delete(S,MCol,1);
    MemoSetLine(MRow,S);
    Dec(MCol);
   End
    Else
   If MRow>1 Then Begin
    T:=PS(MemoL[MRow-1]);
    MCol:=Length(T);
    MemoSetLine(MRow-1,Copy(T+S,1,255));
    MemoDeleteLine(MRow);
    MRow:=MRow-1;
   End;
   Changed:=True;
  End;
  kbDel:Begin
   If(Sh and ssShift)<>0 Then MemoCopySel(True) Else
   If MSelA>0 Then Begin
    MemoCopySel(True);
   End
    Else
   If MCol<Length(S)Then Begin
    Delete(S,MCol+1,1);
    MemoSetLine(MRow,S);
   End
    Else
   If MRow<MemoN Then Begin
    MemoSetLine(MRow,Copy(S+PS(MemoL[MRow+1]),1,255));
    MemoDeleteLine(MRow+1);
   End;
   Changed:=True;
  End;
  1:Begin
   MSelA:=1;
   MSelB:=MemoN;
  End;
  3:MemoCopySel(False);
  24:Begin
   MemoCopySel(True);
   Changed:=True;
  End;
  22:Begin
   MemoPaste;
   Changed:=True;
  End;
  25:Begin
   MemoDeleteLine(MRow);
   Changed:=True;
  End;
  kbIns:If(Sh and ssCtrl)<>0 Then MemoCopySel(False) Else
        If(Sh and ssShift)<>0 Then Begin
         MemoPaste;
         Changed:=True;
        End;
  Else If(K>=32)and(K<256)Then Begin
   If Length(S)<255 Then Begin
    Insert(Chr(K),S,MCol+1);
    MemoSetLine(MRow,S);
    Inc(MCol);
    Changed:=True;
   End;
  End
   Else
  Begin
   MemoKey:=frNone;
   Exit;
  End;
 End;
 If Not(K in[1,3])Then MSelA:=0;
 MemoEnsure(F,I);
 If Changed Then MemoStore(F,I);
 GFieldDraw(F,I);
End;

 { Liste deroulante : ouvre la liste des choix }
Procedure ComboOpen(F:PForm;I:Integer);
Var
 M,J:Integer;
 R:LongInt;
Begin
 M:=MDyn;
 For J:=1 to FieldCount(F^.F[I].Opts,'|')do MAdd(M,ComboLbl(F^.F[I].Opts,J),'',cmItem+J);
 GListCur:=ComboIndex(F^.F[I].Opts,FValue(F,I));
 R:=GPopup(M,F^.F[I].X,F^.F[I].Y+F^.F[I].H+2,0);
 GListCur:=0;
 If R>cmItem Then FSetValue(F,I,ComboVal(F^.F[I].Opts,R-cmItem));
 GFieldDraw(F,I);
End;

Procedure ComboStep(F:PForm;I,D:Integer);
Var
 K,N:Integer;
Begin
 N:=FieldCount(F^.F[I].Opts,'|');
 K:=ComboIndex(F^.F[I].Opts,FValue(F,I))+D;
 If K<1 Then K:=1;
 If K>N Then K:=N;
 FSetValue(F,I,ComboVal(F^.F[I].Opts,K));
 GFieldDraw(F,I);
End;

Procedure CheckToggle(F:PForm;I:Integer);
Begin
 If F^.F[I].Kind=fkInf Then Begin
  If FChecked(F,I)Then FSetValue(F,I,'1')
                  Else FSetValue(F,I,'INFINITE');
 End
  Else
 FSetValue(F,I,BoolStr(Not FChecked(F,I)));
 GFieldDraw(F,I);
End;

Procedure FileBrowse(F:PForm;I:Integer);
Var
 S,Flt:String;
 Save:Boolean;
Begin
 S:=FValue(F,I);
 Flt:=F^.F[I].Opts;
 Save:=(Flt<>'')and(Flt[1]='>');
 If Save Then Delete(Flt,1,1);
 If GFileDialog(F^.F[I].Lbl,Flt,Save,S)Then Begin
  FSetValue(F,I,S);
  If(F^.Focus=I)and(EdForm=F)Then Begin
   EdBuf:=S;
   EdPos:=Length(S);
   EdAnc:=-1;
   EdEnsure;
  End;
 End;
 GRedrawAll;
End;

 { Commandes d'edition sur le champ actif (couper, copier, coller...) }
Function GFieldCmd(Cmd:Word):Boolean;
Var
 F:PForm;
 I:Integer;
Begin
 GFieldCmd:=False;
 F:=EdForm;
 If(F=NIL)or(EdIdx<1)or(F^.Focus<>EdIdx)Then Exit;
 I:=EdIdx;
 If F^.F[I].Kind=fkMemo Then Begin
  GFieldCmd:=True;
  Case Cmd of
   cmFCut,cmCut:MemoKey(F,I,24,0);
   cmFCopy,cmCopy:MemoKey(F,I,3,0);
   cmFPaste,cmPaste:MemoKey(F,I,22,0);
   cmFSelAll,cmSelAll:MemoKey(F,I,1,0);
   cmFClear,cmDelete:Begin
    MSelA:=1;
    MSelB:=MemoN;
    MemoKey(F,I,24,0);
   End;
   Else GFieldCmd:=False;
  End;
  Exit;
 End;
 If Not FIsEdit(F,I)Then Exit;
 GFieldCmd:=True;
 Case Cmd of
  cmFCut,cmCut:Begin
   If EdSelText=''Then Begin
    EdAnc:=0;
    EdPos:=Length(EdBuf);
   End;
   ClipSetStr(EdSelText);
   EdDelSel;
  End;
  cmFCopy,cmCopy:If EdSelText=''Then ClipSetStr(EdBuf)
                                Else ClipSetStr(EdSelText);
  cmFPaste,cmPaste:EdInsert(ClipStr);
  cmFSelAll,cmSelAll:Begin
   EdAnc:=0;
   EdPos:=Length(EdBuf);
  End;
  cmFClear:Begin
   EdBuf:='';
   EdPos:=0;
   EdAnc:=-1;
  End;
  cmDelete:Begin
   If EdSelText<>''Then EdDelSel
                   Else Delete(EdBuf,EdPos+1,1);
  End;
  Else GFieldCmd:=False;
 End;
 EdEnsure;
 EdCommit;
 GFieldDraw(F,I);
End;

 { Insertion d'un texte (fonction, variable) dans le champ actif }
Function GFieldInsert(Const S:String):Boolean;
Var
 F:PForm;
 I:Integer;
 T:String;
Begin
 GFieldInsert:=False;
 F:=EdForm;
 If(F=NIL)or(EdIdx<1)Then Exit;
 I:=EdIdx;
 If FIsEdit(F,I)Then Begin
  EdInsert(S);
  EdEnsure;
  EdCommit;
 End
  Else
 If F^.F[I].Kind=fkMemo Then Begin
  T:=PS(MemoL[MRow]);
  Insert(S,T,MCol+1);
  MemoSetLine(MRow,Copy(T,1,255));
  Inc(MCol,Length(S));
  MemoEnsure(F,I);
  MemoStore(F,I);
 End
  Else
 Exit;
 GFieldDraw(F,I);
 GFieldInsert:=True;
End;

Function GFormKey(F:PForm;K:Word;Sh:Byte):LongInt;
Var
 I,P:Integer;
 Shift:Boolean;
Begin
 GFormKey:=frNone;
 I:=F^.Focus;
 If(I<1)or(I>F^.N)Then Exit;
 Shift:=(Sh and ssShift)<>0;
 GFormKey:=frDone;
 Case F^.F[I].Kind of
  fkMemo:GFormKey:=MemoKey(F,I,K,Sh);
  fkCheck,fkInf:Case K of
   32:CheckToggle(F,I);
   kbEnter:GFormKey:=frAccept;
   Else GFormKey:=frNone;
  End;
  fkButton:Case K of
   32,kbEnter:GFormKey:=frCmd+StrToLong(F^.F[I].Opts,0);
   Else GFormKey:=frNone;
  End;
  fkCombo:Case K of
   32,kbF4:ComboOpen(F,I);
   kbUp:ComboStep(F,I,-1);
   kbDown:ComboStep(F,I,1);
   kbHome:ComboStep(F,I,-100);
   kbEnd:ComboStep(F,I,100);
   kbEnter:GFormKey:=frAccept;
   Else GFormKey:=frNone;
  End;
  fkText,fkNum,fkFile:Begin
   Case K of
    kbLeft,kbRight,kbHome,kbEnd,kbCtrlLeft,kbCtrlRight:Begin
     If Shift Then Begin
      If EdAnc<0 Then EdAnc:=EdPos;
     End
      Else
     EdAnc:=-1;
     Case K of
      kbLeft:Dec(EdPos);
      kbRight:Inc(EdPos);
      kbHome:EdPos:=0;
      kbEnd:EdPos:=Length(EdBuf);
      kbCtrlLeft:Begin
       P:=EdPos;
       While(P>0)and(EdBuf[P]=' ')do Dec(P);
       While(P>0)and(EdBuf[P]<>' ')do Dec(P);
       EdPos:=P;
      End;
      kbCtrlRight:Begin
       P:=EdPos+1;
       While(P<=Length(EdBuf))and(EdBuf[P]<>' ')do Inc(P);
       While(P<=Length(EdBuf))and(EdBuf[P]=' ')do Inc(P);
       EdPos:=P-1;
      End;
     End;
    End;
    kbBack:Begin
     If EdSelText<>''Then EdDelSel Else
     If EdPos>0 Then Begin
      Delete(EdBuf,EdPos,1);
      Dec(EdPos);
     End;
    End;
    kbDel:Begin
     If Shift Then Begin
      GFieldCmd(cmFCut);
      Exit;
     End;
     If EdSelText<>''Then EdDelSel
                     Else Delete(EdBuf,EdPos+1,1);
    End;
    kbIns:Begin
     If(Sh and ssCtrl)<>0 Then GFieldCmd(cmFCopy) Else
     If Shift Then GFieldCmd(cmFPaste);
     Exit;
    End;
    1:Begin
     GFieldCmd(cmFSelAll);
     Exit;
    End;
    3:Begin
     GFieldCmd(cmFCopy);
     Exit;
    End;
    24:Begin
     GFieldCmd(cmFCut);
     Exit;
    End;
    22:Begin
     GFieldCmd(cmFPaste);
     Exit;
    End;
    kbEnter:Begin
     GFormKey:=frAccept;
     Exit;
    End;
    kbF4:If F^.F[I].Kind=fkFile Then Begin
     FileBrowse(F,I);
     Exit;
    End;
    Else If(K>=32)and(K<256)Then EdInsert(Chr(K))
     Else
    Begin
     GFormKey:=frNone;
     Exit;
    End;
   End;
   EdEnsure;
   EdCommit;
   GFieldDraw(F,I);
  End;
  Else GFormKey:=frNone;
 End;
End;

 { Champ situe sous la souris (0 = aucun) }
Function GFormHit(F:PForm;MX,MY:Integer):Integer;
Var
 I:Integer;
Begin
 GFormHit:=0;
 For I:=1 to F^.N do With F^.F[I] do If Kind<>fkNote Then Begin
  If(Kind in[fkCheck,fkInf])Then Begin
   If GuIn(MX,MY,F^.F[I].X-2,F^.F[I].Y-2,F^.F[I].X+20+Length(Fr(Lbl))*8,F^.F[I].Y+H+1)Then GFormHit:=I;
  End
   Else
  If Kind=fkFile Then Begin
   If GuIn(MX,MY,F^.F[I].X,F^.F[I].Y-1,F^.F[I].X+W+24,F^.F[I].Y+H+1)Then GFormHit:=I;
  End
   Else
  If GuIn(MX,MY,F^.F[I].X,F^.F[I].Y,F^.F[I].X+W,F^.F[I].Y+H)Then GFormHit:=I;
 End;
End;

Procedure GFieldMenu(F:PForm;I:Integer;X,Y:Integer);
Var
 M:Integer;
 R:LongInt;
Begin
 M:=MDyn;
 MAdd(M,'Couper','Ctrl+X',cmFCut);
 MAdd(M,'Copier','Ctrl+C',cmFCopy);
 MAdd(M,'Coller','Ctrl+V',cmFPaste);
 MAdd(M,'Effacer','',cmFClear);
 MSep(M);
 MAdd(M,'Tout se~lectionner','Ctrl+A',cmFSelAll);
 MSep(M);
 MSub(M,'Inse~rer une fonction',mnFunc);
 R:=GPopup(M,X,Y,0);
 If R>cmFunc Then GFieldInsert(FuncText[R-cmFunc]) Else
 If R>0 Then GFieldCmd(R);
End;

 { Clic dans le formulaire. Retourne frNone si le clic est ailleurs. }
Function GFormMouse(F:PForm;Var E:TGEvent):LongInt;
Var
 I,R,VC,Row:Integer;
 Ev:TGEvent;
Begin
 GFormMouse:=frNone;
 I:=GFormHit(F,E.X,E.Y);
 If I=0 Then Exit;
 GFormMouse:=frDone;
 With F^.F[I] do Begin
  If Kind=fkButton Then Begin
   GFormFocus(F,I);
   GuBegin;
   GuButton(X,Y,X+W,Y+H,Fr(Lbl),True,True);
   GuEnd;
   Repeat
    GuWait(Ev);
   Until(Ev.What=evUp)or(Ev.What=evKey);
   GFieldDraw(F,I);
   If GuIn(Ev.X,Ev.Y,X,Y,X+W,Y+H)or(Ev.What=evKey)Then GFormMouse:=frCmd+StrToLong(Opts,0);
   Exit;
  End;
  GFormFocus(F,I);
  Case Kind of
   fkCheck,fkInf:If E.Btn=1 Then CheckToggle(F,I);
   fkCombo:ComboOpen(F,I);
   fkText,fkNum,fkFile:Begin
    If(Kind=fkFile)and(E.X>X+W)Then Begin
     FileBrowse(F,I);
     Exit;
    End;
    If E.Btn=2 Then Begin
     GFieldMenu(F,I,E.X,E.Y);
     Exit;
    End;
    If E.Dbl Then Begin
     EdAnc:=0;
     EdPos:=Length(EdBuf);
    End
     Else
    Begin
     EdPos:=EdOfs+(E.X-X-3+4)div 8;
     EdAnc:=-1;
    End;
    EdEnsure;
    GFieldDraw(F,I);
   End;
   fkMemo:Begin
    If E.Btn=2 Then Begin
     GFieldMenu(F,I,E.X,E.Y);
     Exit;
    End;
    R:=MemoRows(F,I);
    If(MemoN>R)and(E.X>=X+W-12)Then Begin
     Case GuScrollHit(X+W-12,Y,X+W,Y+H,E.Y,MTop-1,R,MemoN)of
      1:Dec(MTop);
      2:Dec(MTop,R);
      4:Inc(MTop,R);
      5:Inc(MTop);
      3:MTop:=GuScrollPos(Y,Y+H,12,E.Y,R,MemoN)+1;
     End;
     If MTop>MemoN-R+1 Then MTop:=MemoN-R+1;
     If MTop<1 Then MTop:=1;
     If MRow<MTop Then MRow:=MTop;
     If MRow>MTop+R-1 Then MRow:=MTop+R-1;
    End
     Else
    Begin
     VC:=(W-6)div 8;
     Row:=MTop+(E.Y-Y-3)div 12;
     If Row>MemoN Then Row:=MemoN;
     If Row<1 Then Row:=1;
     MRow:=Row;
     MCol:=(E.X-X-3+4)div 8;
     MSelA:=0;
     If E.Dbl Then Begin
      MSelA:=MRow;
      MSelB:=MRow;
     End;
    End;
    MemoEnsure(F,I);
    GFieldDraw(F,I);
   End;
  End;
 End;
End;

{ -------------------------------------------------------------------
  Interface graphique : fenetre principale (barre d'outils, arbre,
  panneau des proprietes, vues des recepteurs, barre d'etat)
  ------------------------------------------------------------------- }

Const
 {$IFDEF FPC}
 MaxVis=3000;
 MaxCap=300;
 CapReqMax=4096;
 CapHdrMax=4096;
 CapBodyMax=32768;
 MaxResLn=600;
 {$ELSE}
 MaxVis=400;
 MaxCap=40;
 CapReqMax=512;
 CapHdrMax=512;
 CapBodyMax=1024;
 MaxResLn=120;
 {$ENDIF}
 GTRowH=16;
 MaxTb=24;
 ChartName:Array[1..gkLast] of String[24]=(
  'Temps de re~ponse','De~bit','Unite~s actives','Centiles','Distribution','Octets');

Type
 PCap=^TCap;
 TCap=Record
  Lbl:String[80];
  Ok:Boolean;
  CodeS:String[16];
  Msg:String[80];
  Fail:String[160];
  Target:String;
  Thr:String[60];
  TS,El,Lat,Con,Bytes,Sent:LongInt;
  Data:PByteArr;
  ReqL,HdrL,BodyL:LongInt;
 End;

Var
 GSel:PGNode;
 GVis:Array[1..MaxVis] of PGNode;
 GVisD:Array[1..MaxVis] of Byte;
 GVisN,GTreeTop:Integer;
 GFocus:Byte;           { 0 = arbre, 1 = proprietes, 2 = vue du recepteur }
 GSplit:Integer;
 GTbY2,GMainY1,GMainY2:Integer;
 GModified:Boolean;
 GFileName:String;
 GStatus:String;
 GClipNode:PGNode;
 GRunning:Boolean;
 GRunTotal:LongInt;
 GDropTarget:PGNode;
 TbN:Integer;
 TbCap:Array[1..MaxTb] of String[14];
 TbTip:Array[1..MaxTb] of String[60];
 TbCmd:Array[1..MaxTb] of Word;
 TbIco:Array[1..MaxTb] of Byte;
 TbX1,TbX2:Array[1..MaxTb] of Integer;
 GTbHot:Integer;
  { Vues des recepteurs }
 GViewY1:Integer;
 GTblTop,GTblSel:Integer;
 GChartKind:Integer;
 Caps:Array[1..MaxCap] of PCap;
 CapN:Integer;
 GResSel,GResTop,GResTab,GResTxtTop:Integer;
 ResLn:Array[1..MaxResLn] of PStr;
 ResLnN:Integer;
 ResFor:PCap;
  { Options }
 OptToolbar,OptOpenHtml,OptKeepBody,OptConfirm:Boolean;
 OptSummary,OptMaxCap:Integer;
 GSnapNode:PGNode;
 GSnapField:Integer;

Procedure GUndoPush;Forward;
Procedure GExec(Cmd:Word);Forward;
Procedure GDlgPaintAll;Forward;

{ --- Parcours de l'arbre --------------------------------------------- }

Procedure GBuildVis;

 Procedure Walk(N:PGNode;D:Integer);
 Var
  C:PGNode;
 Begin
  If GVisN>=MaxVis Then Exit;
  Inc(GVisN);
  GVis[GVisN]:=N;
  GVisD[GVisN]:=D;
  If N^.Open Then Begin
   C:=N^.First;
   While C<>NIL do Begin
    Walk(C,D+1);
    C:=C^.Next;
   End;
  End;
 End;

Begin
 GVisN:=0;
 If GRoot<>NIL Then Walk(GRoot,0);
End;

Function GVisIndex(N:PGNode):Integer;
Var
 I:Integer;
Begin
 GVisIndex:=0;
 For I:=1 to GVisN do If GVis[I]=N Then Begin
  GVisIndex:=I;
  Exit;
 End;
End;

Function GTreeRows:Integer;
Begin
 GTreeRows:=(GMainY2-GMainY1-4)div GTRowH;
End;

 { Rang (ordre prefixe) d'un noeud et noeud d'un rang }
Function GPreIndex(N:PGNode):Integer;
Var
 C:Integer;
 Found:Boolean;

 Procedure Walk(P:PGNode);
 Var
  Q:PGNode;
 Begin
  If Found Then Exit;
  Inc(C);
  If P=N Then Begin
   Found:=True;
   Exit;
  End;
  Q:=P^.First;
  While(Q<>NIL)and Not Found do Begin
   Walk(Q);
   Q:=Q^.Next;
  End;
 End;

Begin
 C:=0;
 Found:=False;
 If GRoot<>NIL Then Walk(GRoot);
 If Found Then GPreIndex:=C
          Else GPreIndex:=1;
End;

Function GPreNode(Idx:Integer):PGNode;
Var
 C:Integer;
 R:PGNode;

 Procedure Walk(P:PGNode);
 Var
  Q:PGNode;
 Begin
  If R<>NIL Then Exit;
  Inc(C);
  If C=Idx Then Begin
   R:=P;
   Exit;
  End;
  Q:=P^.First;
  While(Q<>NIL)and(R=NIL)do Begin
   Walk(Q);
   Q:=Q^.Next;
  End;
 End;

Begin
 C:=0;
 R:=NIL;
 If GRoot<>NIL Then Walk(GRoot);
 If R=NIL Then R:=GRoot;
 GPreNode:=R;
End;

 { Etat deplie des noeuds (ordre prefixe) }
Function GOpenMask:String;
Var
 S:String;

 Procedure Walk(P:PGNode);
 Var
  Q:PGNode;
 Begin
  If Length(S)>=255 Then Exit;
  If P^.Open Then S:=S+'1'
             Else S:=S+'0';
  Q:=P^.First;
  While Q<>NIL do Begin
   Walk(Q);
   Q:=Q^.Next;
  End;
 End;

Begin
 S:='';
 If GRoot<>NIL Then Walk(GRoot);
 GOpenMask:=S;
End;

Procedure GSetOpenMask(Const S:String);
Var
 C:Integer;

 Procedure Walk(P:PGNode);
 Var
  Q:PGNode;
 Begin
  Inc(C);
  If C<=Length(S)Then P^.Open:=S[C]='1';
  Q:=P^.First;
  While Q<>NIL do Begin
   Walk(Q);
   Q:=Q^.Next;
  End;
 End;

Begin
 C:=0;
 If GRoot<>NIL Then Walk(GRoot);
End;

{ --- Capture des echantillons (arbre de resultats) ------------------- }

Procedure CapFree(Var C:PCap);
Begin
 If C=NIL Then Exit;
 If C^.Data<>NIL Then FreeMem(C^.Data,C^.ReqL+C^.HdrL+C^.BodyL+1);
 Dispose(C);
 C:=NIL;
End;

Procedure CapClear;
Var
 I:Integer;
Begin
 For I:=1 to CapN do CapFree(Caps[I]);
 CapN:=0;
 GResSel:=0;
 GResTop:=1;
 GResTxtTop:=1;
 ResFor:=NIL;
End;

Procedure GuiCaptureSample(V:PVU;S:PStep;Ok:Boolean;Code:Word;Const CodeStr,Msg,Fail,Target:String;
                           El,Lat,Con:LongInt);
Var
 C:PCap;
 I,Lim:Integer;
 RL,HL,BL:LongInt;
Begin
 Lim:=OptMaxCap;
 If(Lim<1)or(Lim>MaxCap)Then Lim:=MaxCap;
 If CapN>=Lim Then Begin
  CapFree(Caps[1]);
  For I:=1 to CapN-1 do Caps[I]:=Caps[I+1];
  Dec(CapN);
  If GResSel>0 Then Dec(GResSel);
  If GResTop>1 Then Dec(GResTop);
  ResFor:=NIL;
 End;
 New(C);
 If(V^.LabelIdx>0)and(V^.LabelIdx<=LabelCount)Then C^.Lbl:=Labels[V^.LabelIdx].Name
                                              Else C^.Lbl:=S^.Name;
 C^.Ok:=Ok;
 C^.CodeS:=Copy(CodeStr,1,16);
 C^.Msg:=Copy(Msg,1,80);
 C^.Fail:=Copy(Fail,1,160);
 C^.Target:=Target;
 C^.Thr:=Copy(ThreadName(V),1,60);
 C^.TS:=Round(V^.T0);
 C^.El:=El;
 C^.Lat:=Lat;
 C^.Con:=Con;
 C^.Bytes:=V^.RecvBytes;
 C^.Sent:=V^.SentBytes;
 RL:=0;
 HL:=0;
 BL:=0;
 If V^.ReqBuf<>NIL Then RL:=MinL(V^.ReqLen,CapReqMax);
 If V^.HdrBuf<>NIL Then HL:=MinL(V^.HdrLen,CapHdrMax);
 If V^.BodyBuf<>NIL Then BL:=MinL(V^.BodyLen,CapBodyMax);
 If RL<0 Then RL:=0;
 If HL<0 Then HL:=0;
 If BL<0 Then BL:=0;
 C^.ReqL:=RL;
 C^.HdrL:=HL;
 C^.BodyL:=BL;
 GetMem(C^.Data,RL+HL+BL+1);
 If RL>0 Then Move(V^.ReqBuf^,C^.Data^[0],RL);
 If HL>0 Then Move(V^.HdrBuf^,C^.Data^[RL],HL);
 If BL>0 Then Move(V^.BodyBuf^,C^.Data^[RL+HL],BL);
 Inc(CapN);
 Caps[CapN]:=C;
End;

Procedure ResFree;
Var
 I:Integer;
Begin
 For I:=1 to ResLnN do FreePStr(ResLn[I]);
 ResLnN:=0;
End;

Procedure ResAdd(Const S:String;Width:Integer);
Var
 T:String;
Begin
 T:=S;
 If Width<10 Then Width:=10;
 Repeat
  If ResLnN>=MaxResLn Then Exit;
  Inc(ResLnN);
  ResLn[ResLnN]:=NewPStr(Copy(T,1,Width));
  Delete(T,1,Width);
 Until T='';
End;

Procedure ResAddBytes(P:PByteArr;Start,Len:LongInt;Width:Integer);
Var
 I:LongInt;
 S:String;
 B:Byte;
Begin
 S:='';
 For I:=Start to Start+Len-1 do Begin
  B:=P^[I];
  If B=10 Then Begin
   ResAdd(S,Width);
   S:='';
  End
   Else
  If B<>13 Then Begin
   If B=9 Then S:=S+'  ' Else
   If B<32 Then S:=S+'.'
           Else S:=S+Chr(B);
   If Length(S)>=250 Then Begin
    ResAdd(S,Width);
    S:='';
   End;
  End;
  If ResLnN>=MaxResLn Then Exit;
 End;
 If S<>''Then ResAdd(S,Width);
End;

Procedure ResBuild(C:PCap;Width:Integer);
Begin
 ResFree;
 ResFor:=C;
 GResTxtTop:=1;
 If C=NIL Then Exit;
 Case GResTab of
  2:Begin
   If C^.ReqL=0 Then ResAdd(Fr('(Aucune donne~e de reque^te conserve~e)'),Width)
                Else ResAddBytes(C^.Data,0,C^.ReqL,Width);
  End;
  3:Begin
   If C^.HdrL+C^.BodyL=0 Then ResAdd(Fr('(Aucune donne~e de re~ponse conserve~e)'),Width);
   If C^.HdrL>0 Then ResAddBytes(C^.Data,C^.ReqL,C^.HdrL,Width);
   If(C^.HdrL>0)and(C^.BodyL>0)Then ResAdd('',Width);
   If C^.BodyL>0 Then ResAddBytes(C^.Data,C^.ReqL+C^.HdrL,C^.BodyL,Width);
  End;
  Else Begin
   ResAdd(Fr('Libelle~ : ')+C^.Lbl,Width);
   ResAdd(Fr('Unite~ : ')+C^.Thr,Width);
   ResAdd(Fr('Cible : ')+C^.Target,Width);
   ResAdd('',Width);
   If C^.Ok Then ResAdd(Fr('Succe`s : oui'),Width)
            Else ResAdd(Fr('Succe`s : NON'),Width);
   ResAdd(Fr('Code de re~ponse : ')+C^.CodeS,Width);
   ResAdd('Message : '+C^.Msg,Width);
   If C^.Fail<>''Then ResAdd(Fr('E~chec : ')+C^.Fail,Width);
   ResAdd('',Width);
   ResAdd(Fr('Dure~e : ')+IStr(C^.El)+' ms',Width);
   ResAdd(Fr('Latence : ')+IStr(C^.Lat)+' ms',Width);
   ResAdd(Fr('Connexion : ')+IStr(C^.Con)+' ms',Width);
   ResAdd(Fr('Octets rec%us : ')+IStr(C^.Bytes),Width);
   ResAdd(Fr('Octets envoye~s : ')+IStr(C^.Sent),Width);
   ResAdd(Fr('De~but : +')+IStr(C^.TS)+' ms',Width);
  End;
 End;
End;

{ --- Barre d'outils --------------------------------------------------- }

Procedure TbAdd(Const Cap,Tip:String;Cmd:Word;Ico:Byte);
Begin
 If TbN>=MaxTb Then Exit;
 Inc(TbN);
 TbCap[TbN]:=Cap;
 TbTip[TbN]:=Tip;
 TbCmd[TbN]:=Cmd;
 TbIco[TbN]:=Ico;
End;

Function GTbLimit:Integer;
Begin
 GTbLimit:=GuW-180;
End;

Function TbShort(Const S:String):String;
Begin
 If S='Nouveau'Then TbShort:='Nouv.' Else
 If S='Ouvrir'Then TbShort:='Ouvr.' Else
 If S='Enreg.'Then TbShort:='Enr.' Else
 If S='Couper'Then TbShort:='Cou.' Else
 If S='Copier'Then TbShort:='Cop.' Else
 If S='Coller'Then TbShort:='Col.' Else
 If S='Suppr.'Then TbShort:='Sup.' Else
 If S='Activer'Then TbShort:='Act.' Else
 If(S='De~marrer')or(S='Arre^ter')Then TbShort:='' Else
 If S='Effacer'Then TbShort:='Eff.' Else
 If S='Graphiques'Then TbShort:='Graph.' Else
 If S='Chercher'Then TbShort:='Rech.'
                Else TbShort:=S;
End;

Procedure GBuildToolbar;
Var
 I,X,W,Pass:Integer;
Begin
 TbN:=0;
 TbAdd('Nouveau','Nouveau plan de test (Ctrl+N)',cmNew,0);
 TbAdd('Ouvrir','Ouvrir un plan .PMT ou .JMX (Ctrl+O)',cmOpen,0);
 TbAdd('Enreg.','Enregistrer le plan (Ctrl+S)',cmSave,0);
 TbAdd('','',0,0);
 TbAdd('De~marrer','De~marrer le test (Ctrl+R)',cmStart,1);
 TbAdd('','De~marrer sans pauses (F6)',cmStartNoPause,2);
 TbAdd('Arre^ter','Arre^ter le test (E~chap)',cmStop,3);
 TbAdd('','Arre^t imme~diat',cmShutdown,4);
 TbAdd('Effacer','Effacer les re~sultats (Ctrl+E)',cmClear,0);
 TbAdd('','',0,0);
 TbAdd('+','Ajouter un e~le~ment (Inser)',cmAddMenu,0);
 TbAdd('Couper','Couper (Ctrl+X)',cmCut,0);
 TbAdd('Copier','Copier (Ctrl+C)',cmCopy,0);
 TbAdd('Coller','Coller (Ctrl+V)',cmPaste,0);
 TbAdd('Suppr.','Supprimer l''e~le~ment (Suppr)',cmDelete,0);
 TbAdd('Activer','Activer / de~sactiver (Ctrl+T)',cmToggle,0);
 TbAdd('','',0,0);
 TbAdd('Graphiques','Graphiques en plein e~cran (Ctrl+G)',cmCharts,0);
 TbAdd('HTML','Tableau de bord HTML',cmHtml,0);
 TbAdd('Chercher','Rechercher (Ctrl+F)',cmFind,0);
 TbAdd('?','Aide (F1)',cmHelp,0);
 For Pass:=1 to 2 do Begin
  X:=4;
  For I:=1 to TbN do Begin
   If TbCmd[I]=0 Then W:=6
    Else
   Begin
    W:=Length(Fr(TbCap[I]))*8+12;
    If TbIco[I]<>0 Then Begin
     Inc(W,14);
     If TbCap[I]=''Then W:=24;
    End;
   End;
   TbX1[I]:=X;
   TbX2[I]:=X+W-1;
   Inc(X,W+2);
  End;
  If(Pass=1)and(X>GTbLimit)Then For I:=1 to TbN do TbCap[I]:=TbShort(TbCap[I])
   Else
  Break;
 End;
End;

Procedure GDrawTbIcon(Ico:Byte;X,Y:Integer;En:Boolean);
Var
 I:Integer;
 C:Byte;
Begin
 Case Ico of
  1,2:Begin
   If En Then C:=ucGreen
         Else C:=ucDark;
   For I:=0 to 4 do GuLine(X+I,Y+I,X+I,Y+10-I,C);
   If Ico=2 Then For I:=0 to 4 do GuLine(X+5+I,Y+I,X+5+I,Y+10-I,C);
  End;
  3:Begin
   If En Then C:=ucRed
         Else C:=ucDark;
   GuBar(X,Y+1,X+8,Y+9,C);
  End;
  4:Begin
   If En Then C:=ucRed
         Else C:=ucDark;
   GuLine(X,Y+1,X+8,Y+9,C);
   GuLine(X+1,Y+1,X+9,Y+9,C);
   GuLine(X+8,Y+1,X,Y+9,C);
   GuLine(X+9,Y+1,X+1,Y+9,C);
  End;
 End;
End;

Procedure GDrawTbButton(I:Integer;Pressed:Boolean);
Var
 En:Boolean;
 C:Byte;
 TX:Integer;
Begin
 If(TbCmd[I]=0)or(TbX2[I]>GTbLimit)Then Exit;
 En:=GCmdEnabled(TbCmd[I]);
 GuBegin;
 GuBar(TbX1[I],18,TbX2[I],GTbY2-2,ucLight);
 If Pressed Then GuBevel(TbX1[I],18,TbX2[I],GTbY2-2,False) Else
 If I=GTbHot Then GuBevel(TbX1[I],18,TbX2[I],GTbY2-2,True);
 TX:=TbX1[I]+6;
 If TbIco[I]<>0 Then Begin
  GDrawTbIcon(TbIco[I],TX,(18+GTbY2)div 2-6,En);
  Inc(TX,14);
 End;
 If En Then C:=ucBlack
       Else C:=ucDark;
 If Not En Then GuText(TX+1,(18+GTbY2)div 2-3,Fr(TbCap[I]),ucWhite);
 GuText(TX,(18+GTbY2)div 2-4,Fr(TbCap[I]),C);
 GuEnd;
End;

Procedure GDrawRunBox;
Var
 X,Y:Integer;
 S:String;
 El:Real;
Begin
 If Not OptToolbar Then Exit;
 GuBegin;
 X:=GuW-172;
 Y:=18;
 GuBar(X,Y,GuW-3,GTbY2-2,ucLight);
 GuField(X+2,Y+1,GuW-5,GTbY2-3,ucBlack);
 If GRunning Then Begin
  GuBar(X+6,Y+5,X+15,Y+14,ucLGreen);
  El:=(NowMs-TestStartMs)/1000;
  If El<0 Then El:=0;
  S:=IStr(ActiveVU)+'/'+IStr(VUCount)+' '+FmtDuration(El*1000);
 End
  Else
 Begin
  GuBar(X+6,Y+5,X+15,Y+14,ucDark);
  If HaveResults Then S:=IStr(Total.Count)+Fr(' e~ch.')
                 Else S:=Fr('Arre^te~');
 End;
 GuTextFit(X+21,Y+6,GuW-X-30,S,ucLGreen);
 If Total.Errors>0 Then Begin
  S:='!'+IStr(Total.Errors);
  GuText(GuW-12-Length(S)*8,Y+6,S,ucLRed);
 End;
 GuEnd;
End;

Procedure GDrawToolbar;
Var
 I:Integer;
Begin
 If Not OptToolbar Then Exit;
 GuBegin;
 GuBar(0,16,GuW-1,GTbY2,ucLight);
 GuLine(0,16,GuW-1,16,ucWhite);
 GuLine(0,GTbY2,GuW-1,GTbY2,ucDark);
 For I:=1 to TbN do Begin
  If(TbCmd[I]=0)and(TbX1[I]<GTbLimit)Then Begin
   GuLine(TbX1[I]+2,19,TbX1[I]+2,GTbY2-3,ucDark);
   GuLine(TbX1[I]+3,19,TbX1[I]+3,GTbY2-3,ucWhite);
  End
   Else
  GDrawTbButton(I,False);
 End;
 GDrawRunBox;
 GuEnd;
End;

Function GTbAt(X,Y:Integer):Integer;
Var
 I:Integer;
Begin
 GTbAt:=0;
 If Not OptToolbar or(Y<17)or(Y>GTbY2)Then Exit;
 For I:=1 to TbN do If(TbCmd[I]<>0)and(X>=TbX1[I])and(X<=TbX2[I])and(TbX2[I]<=GTbLimit)Then GTbAt:=I;
End;

{ --- Barre d'etat ----------------------------------------------------- }

Procedure GDrawStatus;
Var
 S,T:String;
 Y,W:Integer;
Begin
 GuBegin;
 Y:=GuH-18;
 GuBar(0,Y,GuW-1,GuH-1,ucLight);
 GuLine(0,Y,GuW-1,Y,ucWhite);
 If HaveResults Then
  T:=IStr(Total.Count)+Fr(' e~ch. | ')+RStr(StatErrPct(Total),2)+'% err. | moy. '+
     RStr(StatAvg(Total),0)+' ms | '+RStr(StatRate(Total),1)+'/s'
  Else T:=Fr('Aucun re~sultat');
 W:=Length(T)*8+12;
 If W>GuW div 2 Then W:=GuW div 2;
 GuField(GuW-W-4,Y+3,GuW-5,GuH-4,ucLight);
 GuTextFit(GuW-W,Y+6,W-6,T,ucBlack);
 S:=GStatus;
 If S=''Then Begin
  If GFileName<>''Then S:=GFileName
                  Else S:=Fr('Plan non enregistre~');
  If GModified Then S:=S+Fr(' (modifie~)');
 End;
 GuField(3,Y+3,GuW-W-10,GuH-4,ucLight);
 GuTextFit(7,Y+6,GuW-W-20,S,ucBlack);
 GuEnd;
End;

Procedure GSetStatus(Const S:String);
Begin
 GStatus:=S;
 GDrawStatus;
End;

{ --- Arbre ------------------------------------------------------------ }

Procedure GDrawIcon(N:PGNode;X,Y:Integer);
Var
 C,TC:Byte;
 L:Char;
Begin
 TC:=ucWhite;
 Case N^.Kind of
  nkPlan:Begin C:=ucMagenta; L:='P'; End;
  nkGroup:Begin C:=ucBrown; L:='G'; End;
  nkHttp:Begin C:=ucBlue; L:='H'; End;
  nkTcp:Begin C:=ucBlue; L:='T'; End;
  nkFile:Begin C:=ucBlue; L:='F'; End;
  nkExec:Begin C:=ucBlue; L:='X'; End;
  nkDns:Begin C:=ucBlue; L:='D'; End;
  nkPause:Begin C:=ucBlue; L:='Z'; End;
  nkTx:Begin C:=ucCyan; L:='T'; End;
  nkOnce:Begin C:=ucCyan; L:='1'; End;
  nkIf:Begin C:=ucCyan; L:='?'; End;
  nkLoop:Begin C:=ucCyan; L:='B'; End;
  nkWhile:Begin C:=ucCyan; L:='W'; End;
  nkSimple:Begin C:=ucCyan; L:='S'; End;
  nkHeaders:Begin C:=ucGreen; L:='E'; End;
  nkCookies:Begin C:=ucGreen; L:='C'; End;
  nkDefaults:Begin C:=ucGreen; L:='D'; End;
  nkVars:Begin C:=ucGreen; L:='$'; End;
  nkCsv:Begin C:=ucGreen; L:=','; End;
  nkTimer:Begin C:=ucYellow; L:='M'; TC:=ucBlack; End;
  nkTput:Begin C:=ucYellow; L:='%'; TC:=ucBlack; End;
  nkAssert:Begin C:=ucRed; L:='A'; End;
  nkExtract:Begin C:=ucLMagenta; L:='R'; End;
  nkListener:Begin C:=ucLBlue; L:='L'; End;
  Else Begin C:=ucDark; L:=' '; End;
 End;
 If N^.Off Then Begin
  C:=ucLight;
  TC:=ucDark;
 End;
 GuBar(X,Y,X+11,Y+11,C);
 GuRect(X,Y,X+11,Y+11,ucDark);
 If N^.Kind=nkListener Then Begin
  GuBar(X+2,Y+7,X+3,Y+9,TC);
  GuBar(X+5,Y+4,X+6,Y+9,TC);
  GuBar(X+8,Y+2,X+9,Y+9,TC);
 End
  Else
 If N^.Kind=nkTimer Then Begin
  SetColor(ucBlack);
  Circle(X+6,Y+6,4);
  GuLine(X+6,Y+6,X+6,Y+3,ucBlack);
  GuLine(X+6,Y+6,X+8,Y+6,ucBlack);
 End
  Else
 GuText(X+2,Y+2,L,TC);
End;

Procedure GDrawTreeRow(I:Integer);
Var
 Y,X,XT,R:Integer;
 N:PGNode;
 S:String;
 C,Bg:Byte;
Begin
 R:=I-GTreeTop;
 If(R<0)or(R>=GTreeRows)Then Exit;
 GuBegin;
 Y:=GMainY1+2+R*GTRowH;
 GuBar(1,Y,GSplit-15,Y+GTRowH-1,ucWhite);
 If I<=GVisN Then Begin
  N:=GVis[I];
  X:=4+GVisD[I]*16;
  If N^.First<>NIL Then Begin
   GuBar(X,Y+3,X+8,Y+11,ucWhite);
   GuRect(X,Y+3,X+8,Y+11,ucDark);
   GuLine(X+2,Y+7,X+6,Y+7,ucBlack);
   If Not N^.Open Then GuLine(X+4,Y+5,X+4,Y+9,ucBlack);
  End;
  GDrawIcon(N,X+12,Y+2);
  XT:=X+28;
  S:=Fr(GLabel(N));
  If N=GSel Then Begin
   If GFocus=0 Then Bg:=ucBlue
               Else Bg:=ucLight;
   If GFocus=0 Then C:=ucWhite
               Else C:=ucBlack;
   GuBar(XT-2,Y+1,MinL(XT+Length(S)*8+2,GSplit-15),Y+GTRowH-2,Bg);
  End
   Else
  Begin
   If N^.Mark Then GuBar(XT-2,Y+1,MinL(XT+Length(S)*8+2,GSplit-15),Y+GTRowH-2,ucYellow);
   If N^.Off Then C:=ucDark
             Else C:=ucBlack;
  End;
  GuTextFit(XT,Y+4,GSplit-15-XT,S,C);
  If N^.Off Then GuLine(XT,Y+8,MinL(XT+Length(S)*8,GSplit-15),Y+8,C);
  If N=GDropTarget Then GuRect(XT-3,Y,MinL(XT+Length(S)*8+3,GSplit-15),Y+GTRowH-1,ucRed);
 End;
 GuEnd;
End;

Procedure GDrawTree;
Var
 I,R:Integer;
Begin
 GuBegin;
 R:=GTreeRows;
 GuField(1,GMainY1+1,GSplit-15,GMainY2-1,ucWhite);
 For I:=GTreeTop to GTreeTop+R-1 do GDrawTreeRow(I);
 GuScrollBar(GSplit-13,GMainY1,GSplit-1,GMainY2,GTreeTop-1,R,MaxL(GVisN,1));
 GuEnd;
End;

Procedure GEnsureSelVisible;
Var
 I,R:Integer;
Begin
 GBuildVis;
 I:=GVisIndex(GSel);
 R:=GTreeRows;
 If I=0 Then Exit;
 If I<GTreeTop Then GTreeTop:=I;
 If I>GTreeTop+R-1 Then GTreeTop:=I-R+1;
 If GTreeTop>GVisN-R+1 Then GTreeTop:=GVisN-R+1;
 If GTreeTop<1 Then GTreeTop:=1;
End;

{ --- Panneau des proprietes ------------------------------------------- }

Function GLstType(N:PGNode):Byte;
Begin
 GLstType:=ParseListenerType(GGet(N,'TYPE'));
End;

Procedure GCommonStepFields(F:PForm;Timeout:Boolean);
Begin
 If Timeout Then GAddField(F,fkNum,'De~lai de re~ponse (ms)','TIMEOUT','');
 GAddField(F,fkNum,'Pause apre`s (ms)','THINK','');
 GAddField(F,fkText,'Condition d''exe~cution','IF','');
 GAddField(F,fkCheck,'Une seule fois par unite~ (ite~ration 1)','ONCE','0');
End;

Procedure GBuildForm(N:PGNode);
Var
 F:PForm;
 T:String;
 K:Byte;
 I:Integer;
Begin
 F:=PanelForm;
 GFormReset(F,N);
 If N=NIL Then Exit;
 Case N^.Kind of
  nkPlan:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkText,'Commentaires','COMMENT','');
   GAddField(F,fkCheck,'Exe~cuter les groupes d''unite~s conse~cutivement','SERIAL','0');
   GAddField(F,fkNum,'APDEX : seuil satisfaisant (ms)','APDEX_T','');
   GAddField(F,fkNum,'APDEX : seuil tole~re~ (ms)','APDEX_F','');
   GAddField(F,fkNote,'','',
    'Le plan de test contient les groupes d''unite~s, les e~le~ments de configuration communs et les '+
    're~cepteurs. Cliquez avec le bouton droit sur un e~le~ment de l''arbre pour ajouter, couper, '+
    'copier, coller ou de~sactiver des e~le~ments.');
  End;
  nkGroup:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkCombo,'Apre`s une erreur','ONERROR',
    'CONTINUE=Continuer|NEXTLOOP=Passer a` l''ite~ration suivante|STOPTHREAD=Arre^ter l''unite~|'+
    'STOPTEST=Arre^ter le test');
   GAddField(F,fkNum,'Nombre d''unite~s (utilisateurs)','THREADS','');
   GAddField(F,fkNum,'Monte~e en charge (s)','RAMPUP','');
   GAddField(F,fkText,'Nombre d''ite~rations','LOOPS','');
   GAddField(F,fkInf,'Infini','LOOPS','');
   GAddField(F,fkNum,'Dure~e (s, 0 = sans limite)','DURATION','');
   GAddField(F,fkNum,'De~lai de de~marrage (s)','DELAY','');
   GAddField(F,fkNote,'','',
    'Chaque unite~ virtuelle exe~cute les e~chantillonneurs du groupe dans l''ordre. Les unite~s '+
    'de~marrent progressivement pendant la monte~e en charge.');
  End;
  nkHttp:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkCombo,'Me~thode','METHOD','GET|POST|PUT|DELETE|PATCH|HEAD|OPTIONS');
   GAddField(F,fkText,'URL (ou chemin)','URL','');
   GAddField(F,fkMemo,'Parame`tres (nom=valeur)','PARAM','3');
   GAddField(F,fkText,'Corps de la reque^te','BODY','');
   GAddField(F,fkFile,'Fichier du corps','BODYFILE','');
   GAddField(F,fkCheck,'Suivre les redirections','FOLLOW','1');
   GAddField(F,fkCheck,'Connexion persistante (keep-alive)','KEEPALIVE','1');
   GAddField(F,fkNum,'De~lai de connexion (ms)','CONNECTTIMEOUT','');
   GCommonStepFields(F,True);
  End;
  nkTcp:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkText,'Ho^te:port','HOST','');
   GAddField(F,fkText,'Donne~es a` envoyer','SEND','');
   GAddField(F,fkText,'Texte attendu','EXPECT','');
   GAddField(F,fkCheck,'Lire la re~ponse','READ','1');
   GAddField(F,fkNum,'De~lai de connexion (ms)','CONNECTTIMEOUT','');
   GCommonStepFields(F,True);
   GAddField(F,fkNote,'','','Les se~quences \r, \n et \t sont accepte~es dans les donne~es.');
  End;
  nkFile:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkFile,'Chemin du fichier','PATH','');
   GAddField(F,fkCombo,'Ope~ration','MODE','OPEN=Ouvrir et fermer|READ=Lire le contenu|WRITE=E~crire (cre~er)');
   GAddField(F,fkNum,'Taille a` e~crire (octets)','SIZE','');
   GCommonStepFields(F,False);
  End;
  nkExec:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkFile,'Programme','PROGRAM','');
   GAddField(F,fkText,'Parame`tres','PARAMS','');
   GAddField(F,fkText,'Code de sortie attendu (ANY = tous)','EXITCODE','');
   GCommonStepFields(F,True);
  End;
  nkDns:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkText,'Nom d''ho^te','HOST','');
   GCommonStepFields(F,True);
  End;
  nkPause:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkNum,'Dure~e (ms)','DURATION','');
   GAddField(F,fkNote,'','','Suspend l''unite~ virtuelle pendant la dure~e indique~e (Flow Control Action).');
  End;
  nkTx:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkNote,'','',
    'Produit un e~chantillon supple~mentaire mesurant le temps total des e~chantillonneurs '+
    'enfants. La transaction e~choue si l''un d''eux e~choue.');
  End;
  nkOnce:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkNote,'','','Les e~le~ments enfants ne sont exe~cute~s qu''a` la premie`re ite~ration de chaque unite~.');
  End;
  nkIf:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkText,'Condition','CONDITION','');
   GAddField(F,fkNote,'','',
    'Exemples : ${var}==valeur | ${code}!=200 | ${n}>5 | true. Les e~le~ments enfants ne sont '+
    'exe~cute~s que si la condition est vraie.');
  End;
  nkLoop:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkText,'Nombre de boucles','COUNT','');
   GAddField(F,fkInf,'Infini','COUNT','');
   GAddField(F,fkNote,'','','Re~pe`te les e~le~ments enfants le nombre de fois indique~.');
  End;
  nkWhile:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkText,'Condition','CONDITION','');
   GAddField(F,fkNote,'','','Re~pe`te les e~le~ments enfants tant que la condition est vraie.');
  End;
  nkSimple:Begin
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkNote,'','','Regroupe des e~le~ments sans modifier leur exe~cution.');
  End;
  nkHeaders:Begin
   GAddField(F,fkMemo,'En-te^tes (Nom: valeur)','HEADER','12');
   GAddField(F,fkNote,'','',
    'Une ligne par en-te^te, par exemple Accept: application/json. Pre~fixez une ligne par - '+
    'pour la de~sactiver.');
  End;
  nkCookies:GAddField(F,fkNote,'','',
   'Les te~moins (cookies) rec%us sont conserve~s par chaque unite~ virtuelle et renvoye~s '+
   'automatiquement. Supprimez ou de~sactivez cet e~le~ment pour ne pas les ge~rer.');
  nkDefaults:Begin
   GAddField(F,fkText,'URL de base','BASEURL','');
   GAddField(F,fkText,'Mandataire (ho^te:port)','PROXY','');
   GAddField(F,fkCheck,'Connexions persistantes (keep-alive)','KEEPALIVE','1');
   GAddField(F,fkNum,'De~lai de re~ponse (ms)','TIMEOUT','');
   GAddField(F,fkNum,'De~lai de connexion (ms)','CONNECTTIMEOUT','');
   GAddField(F,fkText,'Agent utilisateur (User-Agent)','USERAGENT','');
   GAddField(F,fkNote,'','','Les chemins relatifs des reque^tes HTTP sont comple~te~s par l''URL de base.');
  End;
  nkVars:Begin
   GAddField(F,fkMemo,'Variables (nom=valeur)','VAR','12');
   GAddField(F,fkNote,'','','Utilisez ${nom} dans les autres e~le~ments. Une ligne par variable.');
  End;
  nkCsv:Begin
   GAddField(F,fkFile,'Fichier','FILE','CSV;TXT');
   GAddField(F,fkText,'Noms des variables (se~pare~s par ,)','VARS','');
   GAddField(F,fkText,'De~limiteur (\t = tabulation)','DELIMITER','');
   GAddField(F,fkCheck,'Recommencer a` la fin du fichier','RECYCLE','1');
   GAddField(F,fkCheck,'Arre^ter l''unite~ a` la fin du fichier','STOPTHREAD','0');
   GAddField(F,fkNote,'','','Chaque ite~ration lit une ligne du fichier et de~finit les variables.');
  End;
  nkTimer:Begin
   GAddField(F,fkCombo,'Type','TIMER','CONSTANT=Constante|UNIFORM=Ale~atoire uniforme|GAUSSIAN=Ale~atoire gaussienne');
   GAddField(F,fkNum,'De~lai (ms)','TIMERDELAY','');
   GAddField(F,fkNum,'E~cart ou plage ale~atoire (ms)','TIMERRANGE','');
   GAddField(F,fkNote,'','','La pause est applique~e avant chaque e~chantillonneur de la porte~e.');
  End;
  nkTput:Begin
   GAddField(F,fkText,'De~bit cible (e~chantillons par minute)','THROUGHPUT','');
   GAddField(F,fkNote,'','','Limite le de~bit de l''ensemble du groupe d''unite~s.');
  End;
  nkAssert:Begin
   GAddField(F,fkCombo,'Type','TYPE',
    'CONTAINS=Corps contient|NOTCONTAINS=Corps ne contient pas|EQUALS=Corps e~gal a`|'+
    'NOTEQUALS=Corps diffe~rent de|CODE=Code de re~ponse|NOTCODE=Code diffe~rent de|'+
    'HEADER=En-te^tes contiennent|NOTHEADER=En-te^tes sans|DURATION=Dure~e max. (ms)|'+
    'MINSIZE=Taille min.|MAXSIZE=Taille max.');
   GAddField(F,fkText,'Valeur','VALUE','');
   GAddField(F,fkNote,'','','Codes : liste se~pare~e par des virgules, 2xx accepte~. Les tailles sont en octets.');
  End;
  nkExtract:Begin
   T:=GGet(N,'TYPE');
   GAddField(F,fkCombo,'Type','TYPE','BOUNDARY=Bornes gauche et droite|REGEX=Expression re~gulie`re|'+
             'JSON=Chemin JSON|HEADER=En-te^te de re~ponse');
   GAddField(F,fkText,'Nom de la variable','VAR','');
   If T='JSON'Then GAddField(F,fkText,'Chemin (ex. $.data.token)','PATH','') Else
   If T='HEADER'Then GAddField(F,fkText,'Nom de l''en-te^te','HEADER','') Else
   If T='REGEX'Then Begin
    GAddField(F,fkText,'Expression (groupe entre parenthe`ses)','REGEX','');
    GAddField(F,fkNum,'Occurrence (1 = premie`re)','MATCH','');
   End
    Else
   Begin
    GAddField(F,fkText,'Borne gauche','LEFT','');
    GAddField(F,fkText,'Borne droite','RIGHT','');
    GAddField(F,fkNum,'Occurrence (1 = premie`re)','MATCH','');
   End;
   GAddField(F,fkText,'Valeur par de~faut','DEFAULT','');
   GAddField(F,fkNote,'','','La valeur extraite est disponible dans ${nom} pour les e~le~ments suivants.');
  End;
  nkListener:Begin
   K:=GLstType(N);
   GAddField(F,fkText,'Nom','NAME','');
   GAddField(F,fkCombo,'Type','TYPE','SUMMARY=Rapport de synthe`se|AGGREGATE=Rapport agre~ge~|'+
    'TREE=Arbre de re~sultats|GRAPH=Graphique de re~sultats|WRITER=E~criture des re~sultats (JTL)|'+
    'HTML=Tableau de bord HTML');
   Case K of
    lkSummary,lkAggregate:Begin
     GAddField(F,fkButton,'Effacer','',IStr(cmLstClear));
     GAddField(F,fkButton,'Copier le tableau','',IStr(cmLstCopy));
     GAddField(F,fkButton,'Enregistrer (CSV)...','',IStr(cmLstCsv));
    End;
    lkTree:GAddField(F,fkButton,'Effacer','',IStr(cmLstClear));
    lkGraph:For I:=1 to gkLast do GAddField(F,fkButton,ChartName[I],'',IStr(cmChart+I-1));
    lkWriter:Begin
     GAddField(F,fkFile,'Fichier JTL','FILE','>JTL;CSV');
     GAddField(F,fkButton,'Ouvrir le fichier','',IStr(cmLstOpenFile));
     GAddField(F,fkNote,'','','Les re~sultats sont e~crits au format CSV de JMeter pendant le test.');
    End;
    lkHtml:Begin
     GAddField(F,fkFile,'Fichier HTML','FILE','>HTML;HTM');
     GAddField(F,fkButton,'Ge~ne~rer et ouvrir','',IStr(cmLstGenHtml));
     GAddField(F,fkNote,'','','Le tableau de bord est produit automatiquement a` la fin de chaque test.');
    End;
   End;
  End;
 End;
End;

Function GPanelX1:Integer;
Begin
 GPanelX1:=GSplit+4;
End;

Procedure GPanelLayout;
Begin
 GFormLayout(PanelForm,GPanelX1,GMainY1+26,GuW-2,GMainY2-2);
 If(GSel<>NIL)and(GSel^.Kind=nkListener)and(GLstType(GSel)in[lkSummary,lkAggregate,lkTree,lkGraph])Then Begin
  GViewY1:=PanelForm^.Bottom;
 End
  Else
 GViewY1:=0;
End;

{ --- Vues des recepteurs ---------------------------------------------- }

Function TblCols(Agg:Boolean):Integer;
Begin
 If Agg Then TblCols:=12
        Else TblCols:=11;
End;

Function TblHead(Agg:Boolean;C:Integer):String;
Const
 HS:Array[1..11] of String[10]=('Libelle~','E~ch.','Moyenne','Min','Max','E~c.type','Err.%',
                                 'De~bit/s','Ko/s rec%.','Ko/s env.','Octets moy');
 HA:Array[1..12] of String[10]=('Libelle~','E~ch.','Moyenne','Me~diane','90%','95%','99%',
                                 'Min','Max','Err.%','De~bit/s','Ko/s');
Begin
 If Agg Then TblHead:=Fr(HA[C])
        Else TblHead:=Fr(HS[C]);
End;

Type
 TRowVals=Array[0..11] of String[40];

Procedure TblRow(Agg:Boolean;Var L:TLabelStat;Lbl:Integer;Var V:TRowVals);
Var
 N:LongInt;
 Sp:Real;
Begin
 Sp:=StatSpanSec(L);
 If Sp<=0 Then Sp:=1;
 V[0]:=L.Name;
 V[1]:=IStr(L.Count);
 V[2]:=RStr(StatAvg(L),0);
 If Agg Then Begin
  N:=HistBuild(Lbl);
  V[3]:=IStr(HistPct(N,50));
  V[4]:=IStr(HistPct(N,90));
  V[5]:=IStr(HistPct(N,95));
  V[6]:=IStr(HistPct(N,99));
  If L.Count>0 Then V[7]:=IStr(L.MinE)
               Else V[7]:='0';
  V[8]:=IStr(L.MaxE);
  V[9]:=RStr(StatErrPct(L),2)+'%';
  V[10]:=RStr(StatRate(L),2);
  V[11]:=RStr(L.SumBytes/1024.0/Sp,2);
 End
  Else
 Begin
  If L.Count>0 Then V[3]:=IStr(L.MinE)
               Else V[3]:='0';
  V[4]:=IStr(L.MaxE);
  V[5]:=RStr(StatStdDev(L),1);
  V[6]:=RStr(StatErrPct(L),2)+'%';
  V[7]:=RStr(StatRate(L),2);
  V[8]:=RStr(L.SumBytes/1024.0/Sp,2);
  V[9]:=RStr(L.SumSent/1024.0/Sp,2);
  If L.Count>0 Then V[10]:=RStr(L.SumBytes/L.Count,0)
               Else V[10]:='0';
 End;
End;

Procedure GDrawTable(Agg:Boolean;X1,Y1,X2,Y2:Integer);
Var
 NC,C,I,R,Rows,Y,CW,LW,X,Total_,Lbl:Integer;
 V:TRowVals;
 Bg,Fg:Byte;
Begin
 GuBegin;
 GuField(X1,Y1,X2,Y2,ucWhite);
 NC:=TblCols(Agg);
 CW:=76;
 LW:=X2-X1-14-(NC-1)*CW;
 While(LW<120)and(NC>4)do Begin
  Dec(NC);
  LW:=X2-X1-14-(NC-1)*CW;
 End;
 GuBar(X1,Y1,X2-13,Y1+GuRowH+1,ucLight);
 GuBevel(X1,Y1,X2-13,Y1+GuRowH+1,True);
 GuText(X1+4,Y1+4,TblHead(Agg,1),ucBlack);
 For C:=2 to NC do GuText(X1+LW+(C-1)*CW-4-Length(TblHead(Agg,C))*8,Y1+4,TblHead(Agg,C),ucBlack);
 Rows:=(Y2-Y1-GuRowH-4)div GuRowH;
 Total_:=LabelCount+1;
 If GTblTop>Total_-Rows+1 Then GTblTop:=Total_-Rows+1;
 If GTblTop<1 Then GTblTop:=1;
 If Not HaveResults Then
  GuText(X1+8,Y1+GuRowH+10,Fr('Aucun re~sultat : de~marrez le test (Ctrl+R).'),ucDark)
  Else
 For R:=0 to Rows-1 do Begin
  I:=GTblTop+R;
  If I>Total_ Then Break;
  Y:=Y1+GuRowH+3+R*GuRowH;
  If I<=LabelCount Then Begin
   Lbl:=I;
   TblRow(Agg,Labels[I],Lbl,V);
  End
   Else
  TblRow(Agg,Total,0,V);
  If I=GTblSel Then Begin
   Bg:=ucBlue;
   Fg:=ucWhite;
  End
   Else
  Begin
   If I>LabelCount Then Bg:=ucLight Else
   If Odd(I)Then Bg:=ucWhite
            Else Bg:=15;
   Fg:=ucBlack;
   If(I<=LabelCount)and(Labels[I].Errors>0)Then Fg:=ucRed;
  End;
  GuBar(X1+1,Y,X2-14,Y+GuRowH-1,Bg);
  GuTextFit(X1+4,Y+3,LW-8,V[0],Fg);
  For C:=2 to NC do Begin
   X:=X1+LW+(C-1)*CW-4-Length(V[C-1])*8;
   GuText(X,Y+3,V[C-1],Fg);
  End;
 End;
 GuScrollBar(X2-12,Y1,X2,Y2,GTblTop-1,Rows,MaxL(Total_,1));
 GuEnd;
End;

Procedure GResGeom(Var LX2,TX1,TY1:Integer);
Begin
 LX2:=GPanelX1+4+(GuW-GPanelX1-8)*38 div 100;
 TX1:=LX2+6;
 TY1:=GViewY1+22;
End;

Procedure GDrawResults;
Var
 LX2,TX1,TY1,X1,Y1,X2,Y2,Rows,R,I,Y,W:Integer;
 C:PCap;
 Fg,Bg:Byte;
 Tabs:Array[1..3] of String[16];
Begin
 GuBegin;
 X1:=GPanelX1+4;
 Y1:=GViewY1;
 X2:=GuW-6;
 Y2:=GMainY2-4;
 GResGeom(LX2,TX1,TY1);
  { Liste des echantillons }
 GuField(X1,Y1,LX2,Y2,ucWhite);
 Rows:=(Y2-Y1-2)div GuRowH;
 If GResTop>CapN-Rows+1 Then GResTop:=CapN-Rows+1;
 If GResTop<1 Then GResTop:=1;
 If CapN=0 Then GuText(X1+6,Y1+6,Fr('Aucun e~chantillon.'),ucDark);
 For R:=0 to Rows-1 do Begin
  I:=GResTop+R;
  If I>CapN Then Break;
  C:=Caps[I];
  Y:=Y1+2+R*GuRowH;
  If I=GResSel Then Begin
   If GFocus=2 Then Bg:=ucBlue
               Else Bg:=ucLight;
   If GFocus=2 Then Fg:=ucWhite
               Else Fg:=ucBlack;
   GuBar(X1+1,Y,LX2-14,Y+GuRowH-1,Bg);
  End
   Else
  Fg:=ucBlack;
  If C^.Ok Then Begin
   GuBar(X1+4,Y+3,X1+11,Y+10,ucGreen);
  End
   Else
  Begin
   GuBar(X1+4,Y+3,X1+11,Y+10,ucRed);
   If I<>GResSel Then Fg:=ucRed;
  End;
  GuTextFit(X1+16,Y+3,LX2-X1-32,C^.Lbl,Fg);
 End;
 GuScrollBar(LX2-12,Y1,LX2,Y2,GResTop-1,Rows,MaxL(CapN,1));
  { Onglets }
 Tabs[1]:=Fr('Re~sultat');
 Tabs[2]:=Fr('Reque^te');
 Tabs[3]:=Fr('Re~ponse');
 GuBar(TX1,Y1,X2,TY1-1,ucLight);
 X1:=TX1;
 For I:=1 to 3 do Begin
  W:=Length(Tabs[I])*8+16;
  If I=GResTab Then Begin
   GuBar(X1,Y1,X1+W,TY1-1,ucWhite);
   GuBevel(X1,Y1,X1+W,TY1+1,True);
  End
   Else
  GuBevel(X1,Y1+3,X1+W,TY1-1,True);
  GuText(X1+8,Y1+7,Tabs[I],ucBlack);
  Inc(X1,W+2);
 End;
  { Texte du detail }
 GuField(TX1,TY1,X2,Y2,ucWhite);
 If(GResSel>0)and(GResSel<=CapN)Then Begin
  If ResFor<>Caps[GResSel]Then ResBuild(Caps[GResSel],(X2-TX1-20)div 8);
  Rows:=(Y2-TY1-4)div 11;
  If GResTxtTop>ResLnN-Rows+1 Then GResTxtTop:=ResLnN-Rows+1;
  If GResTxtTop<1 Then GResTxtTop:=1;
  For R:=0 to Rows-1 do Begin
   I:=GResTxtTop+R;
   If I>ResLnN Then Break;
   GuTextFit(TX1+4,TY1+4+R*11,X2-TX1-20,PS(ResLn[I]),ucBlack);
  End;
  GuScrollBar(X2-12,TY1,X2,Y2,GResTxtTop-1,Rows,MaxL(ResLnN,1));
 End
  Else
 GuText(TX1+6,TY1+6,Fr('Se~lectionnez un e~chantillon.'),ucDark);
 GuEnd;
End;

Procedure GDrawChartView;
Var
 X1,Y1,X2,Y2:Integer;
Begin
 GuBegin;
 X1:=GPanelX1+4;
 Y1:=GViewY1;
 X2:=GuW-6;
 Y2:=GMainY2-4;
 GuField(X1,Y1,X2,Y2,ucWhite);
 If HaveResults and(SampleCount>0)Then Begin
  GrBackend:=gbBgi;
  GrCW:=8;
  GrCH:=10;
  If(GChartKind<1)or(GChartKind>gkLast)Then GChartKind:=1;
  PrepChart(GChartKind,MaxL((X2-X1)div 8,10),True);
  DrawChart(X1+1,Y1+1,X2-X1-1,Y2-Y1-1);
 End
  Else
 GuText(X1+8,Y1+8,Fr('Aucun re~sultat : de~marrez le test (Ctrl+R).'),ucDark);
 GuEnd;
End;

Procedure GDrawView;
Begin
 If(GViewY1=0)or(GSel=NIL)or(GSel^.Kind<>nkListener)Then Exit;
 If GViewY1>GMainY2-40 Then Exit;
 Case GLstType(GSel)of
  lkSummary:GDrawTable(False,GPanelX1+4,GViewY1,GuW-6,GMainY2-4);
  lkAggregate:GDrawTable(True,GPanelX1+4,GViewY1,GuW-6,GMainY2-4);
  lkTree:GDrawResults;
  lkGraph:GDrawChartView;
 End;
End;

Procedure GDrawPanel;
Var
 X1:Integer;
 S:String;
Begin
 GuBegin;
 X1:=GPanelX1;
 GuBar(X1,GMainY1,GuW-1,GMainY2,ucLight);
 If GSel<>NIL Then Begin
  GuBar(X1+2,GMainY1+2,GuW-3,GMainY1+22,ucBlue);
  If GSel^.Kind=nkListener Then S:=Fr(ListenerKindDesc(GLstType(GSel)))
                           Else S:=Fr(GKindName(GSel^.Kind));
  If GSel^.Kind=nkTimer Then S:=Fr(GLabel(GSel));
  GuText(X1+8,GMainY1+8,S,ucWhite);
  GuText(X1+9,GMainY1+8,S,ucWhite);
  If GSel^.Off Then GuText(GuW-8-11*8,GMainY1+8,Fr('(de~sactive~)'),ucYellow);
  GFormDraw(PanelForm);
  GDrawView;
 End;
 GuEnd;
End;

Procedure GDrawSplitter;
Begin
 GuBegin;
 GuBar(GSplit,GMainY1,GSplit+3,GMainY2,ucLight);
 GuLine(GSplit+1,GMainY1,GSplit+1,GMainY2,ucWhite);
 GuLine(GSplit+3,GMainY1,GSplit+3,GMainY2,ucDark);
 GuEnd;
End;

Procedure GLayout;
Begin
 If OptToolbar Then GTbY2:=41
               Else GTbY2:=15;
 GMainY1:=GTbY2+1;
 GMainY2:=GuH-20;
 If GSplit<160 Then GSplit:=160;
 If GSplit>GuW-240 Then GSplit:=GuW-240;
End;

Procedure GRedrawAll;
Begin
 GuBegin;
 GLayout;
 GuBar(0,GMainY2-1,GuW-1,GuH-1,ucLight);
 GDrawMenuBar(0,Not GRunning);
 GDrawToolbar;
 GBuildVis;
 GDrawTree;
 GDrawSplitter;
 GPanelLayout;
 GDrawPanel;
 GDrawStatus;
 GDlgPaintAll;
 GuEnd;
End;

 { Selection d'un noeud : reconstruit le panneau des proprietes }
Procedure GSelect(N:PGNode);
Begin
 If N=NIL Then N:=GRoot;
 GFocus:=0;
 GFormBlur(PanelForm);
 GSel:=N;
 GSnapNode:=NIL;
 GTblSel:=0;
 GTblTop:=1;
 GBuildForm(N);
 GEnsureSelVisible;
 GuBegin;
 GDrawToolbar;
 GDrawTree;
 GPanelLayout;
 GDrawPanel;
 GuEnd;
End;

 { Notifications du moteur de formulaires }
Procedure GBeforeChange(F:PForm);
Begin
 If F<>PanelForm Then Exit;
 If(GSnapNode<>F^.Node)or(GSnapField<>F^.Focus)Then Begin
  GUndoPush;
  GSnapNode:=F^.Node;
  GSnapField:=F^.Focus;
 End;
End;

Procedure GAfterChange(F:PForm;I:Integer);
Var
 K:String;
 Foc:Integer;
Begin
 If F<>PanelForm Then Exit;
 If Not GModified Then Begin
  GModified:=True;
  GDrawStatus;
 End;
 K:=F^.F[I].Key;
 If(K='TYPE')or((K='TIMER')and(GSel<>NIL)and(GSel^.Kind=nkTimer))Then Begin
  Foc:=F^.Focus;
  GBuildForm(GSel);
  GPanelLayout;
  If(Foc>0)and(Foc<=F^.N)Then F^.Focus:=Foc;
  GDrawPanel;
 End;
 GDrawTree;
End;

{ -------------------------------------------------------------------
  Interface graphique : boites de dialogue (messages, formulaires,
  selection de fichiers, visionneuse de texte, graphiques)
  Les boites ouvertes forment une pile : GRedrawAll redessine la
  fenetre principale puis chaque boite, du bas vers le haut.
  ------------------------------------------------------------------- }

Const
 MaxDlg=6;
 dkMsg=1;
 dkForm=2;
 dkFile=3;
 dkText=4;
 dkChart=5;
 mbOk=1;
 mbOkCancel=2;
 mbYesNo=3;
 mbYesNoCancel=4;
 {$IFDEF FPC}
 MaxFEnt=3000;
 MaxView=20000;
 {$ELSE}
 MaxFEnt=300;
 MaxView=1000;
 {$ENDIF}
 {$IFDEF UNIX}
 GDirSep='/';
 {$ELSE}
 GDirSep='\';
 {$ENDIF}

Var
 DlgN:Integer;
 DlgK:Array[1..MaxDlg] of Byte;
 DlgX1,DlgY1,DlgX2,DlgY2:Array[1..MaxDlg] of Integer;
 DlgTitle:Array[1..MaxDlg] of String[80];
 DlgPanelFocus:Integer;
 DlgNode,FileNode:PGNode;
 FileForm:PForm;
  { Boite de message }
 MsgText:String;
 MsgBtnN,MsgFocus:Integer;
 MsgBtnCap:Array[1..4] of String[16];
 MsgBtnCmd:Array[1..4] of Word;
 MsgBtnX1,MsgBtnX2:Array[1..4] of Integer;
 MsgBtnY:Integer;
  { Selection de fichiers }
 FDir:String;
 FEnt:Array[1..MaxFEnt] of PStr;
 FEntDir:Array[1..MaxFEnt] of Boolean;
 FEntSize:Array[1..MaxFEnt] of LongInt;
 FEntN,FSel,FTop:Integer;
 FListFocus:Boolean;
 FLX1,FLY1,FLX2,FLY2:Integer;
 FFilter:String;
  { Visionneuse de texte }
 VwL:Array[1..MaxView] of PStr;
 VwN,VwTop,VwLeft:LongInt;
 VwFind:String;
 VwX1,VwY1,VwX2,VwY2:Integer;
 VwBtnX:Array[1..3] of Integer;
 VwTrunc:Boolean;
  { Graphiques plein ecran }
 ChZoom:Integer;


{ --- Cadres ----------------------------------------------------------- }

Procedure GuWindow(X1,Y1,X2,Y2:Integer;Const Title:String);
Begin
 GuBar(X1,Y1,X2,Y2,ucLight);
 GuRect(X1,Y1,X2,Y2,ucBlack);
 GuBevel(X1+1,Y1+1,X2-1,Y2-1,True);
 GuBar(X1+3,Y1+3,X2-3,Y1+20,ucBlue);
 GuTextFit(X1+8,Y1+8,X2-X1-40,Title,ucWhite);
 GuButton(X2-19,Y1+5,X2-6,Y1+18,'',False,True);
 GuLine(X2-16,Y1+8,X2-9,Y1+15,ucBlack);
 GuLine(X2-16,Y1+15,X2-9,Y1+8,ucBlack);
End;

Function GDlgCloseHit(L,X,Y:Integer):Boolean;
Begin
 GDlgCloseHit:=GuIn(X,Y,DlgX2[L]-19,DlgY1[L]+5,DlgX2[L]-6,DlgY1[L]+18);
End;

Function GDlgPush(K:Byte;W,H:Integer;Const Title:String):Integer;
Begin
 If DlgN=0 Then Begin
  DlgPanelFocus:=PanelForm^.Focus;
  If DlgPanelFocus>0 Then GFormBlur(PanelForm);
 End;
 If DlgN<MaxDlg Then Inc(DlgN);
 If W>GuW-8 Then W:=GuW-8;
 If H>GuH-8 Then H:=GuH-8;
 DlgK[DlgN]:=K;
 DlgX1[DlgN]:=(GuW-W)div 2;
 DlgY1[DlgN]:=(GuH-H)div 2;
 DlgX2[DlgN]:=DlgX1[DlgN]+W-1;
 DlgY2[DlgN]:=DlgY1[DlgN]+H-1;
 DlgTitle[DlgN]:=Title;
 GDlgPush:=DlgN;
End;

Procedure GDlgPop;
Begin
 If DlgN>0 Then Dec(DlgN);
 GRedrawAll;
 If(DlgN=0)and(DlgPanelFocus>0)and(GFocus=1)and(DlgPanelFocus<=PanelForm^.N)Then
  GFormFocus(PanelForm,DlgPanelFocus);
 If DlgN=0 Then DlgPanelFocus:=0;
End;

{ --- Boite de message ------------------------------------------------- }

Procedure MsgPaint(L:Integer);
Var
 Lines:TNoteLines;
 I,N:Integer;
Begin
 GuWindow(DlgX1[L],DlgY1[L],DlgX2[L],DlgY2[L],DlgTitle[L]);
 N:=NoteLines(MsgText,DlgX2[L]-DlgX1[L]-32,Lines);
 For I:=0 to N-1 do GuText(DlgX1[L]+16,DlgY1[L]+34+I*12,Lines[I],ucBlack);
 For I:=1 to MsgBtnN do Begin
  GuButton(MsgBtnX1[I],MsgBtnY,MsgBtnX2[I],MsgBtnY+20,MsgBtnCap[I],False,True);
  If I=MsgFocus Then GuRect(MsgBtnX1[I]+3,MsgBtnY+3,MsgBtnX2[I]-3,MsgBtnY+17,ucBlack);
 End;
End;

Function GMsgBox(Const Title,Text:String;Buttons:Byte):Word;
Var
 Lines:TNoteLines;
 L,N,W,H,I,X,Max:Integer;
 E:TGEvent;
 R:Word;

 Procedure Btn(Const C:String;Cmd:Word);
 Begin
  Inc(MsgBtnN);
  MsgBtnCap[MsgBtnN]:=Fr(C);
  MsgBtnCmd[MsgBtnN]:=Cmd;
 End;

 Function Cancel:Word;
 Begin
  Case Buttons of
   mbOk:Cancel:=cmOk;
   mbYesNo:Cancel:=cmNo;
   Else Cancel:=cmCancel;
  End;
 End;

Begin
 MsgText:=Fr(Text);
 MsgBtnN:=0;
 Case Buttons of
  mbOkCancel:Begin
   Btn('OK',cmOk);
   Btn('Annuler',cmCancel);
  End;
  mbYesNo:Begin
   Btn('Oui',cmYes);
   Btn('Non',cmNo);
  End;
  mbYesNoCancel:Begin
   Btn('Oui',cmYes);
   Btn('Non',cmNo);
   Btn('Annuler',cmCancel);
  End;
  Else Btn('OK',cmOk);
 End;
 MsgFocus:=1;
  { Dimensions }
 Max:=0;
 N:=0;
 For I:=1 to Length(MsgText)do Begin
  If MsgText[I]='|'Then N:=0
   Else
  Begin
   Inc(N);
   If N>Max Then Max:=N;
  End;
 End;
 W:=Max*8+40;
 If W>480 Then W:=480;
 If W<300 Then W:=300;
 If W>GuW-16 Then W:=GuW-16;
 N:=NoteLines(MsgText,W-32,Lines);
 H:=34+N*12+44;
 L:=GDlgPush(dkMsg,W,H,Fr(Title));
 MsgBtnY:=DlgY2[L]-32;
 X:=(DlgX1[L]+DlgX2[L])div 2-(MsgBtnN*90-10)div 2;
 For I:=1 to MsgBtnN do Begin
  MsgBtnX1[I]:=X;
  MsgBtnX2[I]:=X+79;
  Inc(X,90);
 End;
 GuBegin;
 MsgPaint(L);
 GuEnd;
 R:=0;
 Repeat
  GuWait(E);
  Case E.What of
   evKey:Case E.Key of
    kbClosed:R:=Cancel;
    kbEsc:R:=Cancel;
    kbEnter,32:R:=MsgBtnCmd[MsgFocus];
    kbLeft,kbShiftTab,kbUp:Begin
     Dec(MsgFocus);
     If MsgFocus<1 Then MsgFocus:=MsgBtnN;
    End;
    kbRight,kbTab,kbDown:Begin
     If(E.Key=kbTab)and((E.Shift and ssShift)<>0)Then Dec(MsgFocus)
                                                 Else Inc(MsgFocus);
     If MsgFocus>MsgBtnN Then MsgFocus:=1;
     If MsgFocus<1 Then MsgFocus:=MsgBtnN;
    End;
    3:ClipSetStr(MsgText);
    Else If(E.Key>32)and(E.Key<256)Then
     For I:=1 to MsgBtnN do If UpCase(MsgBtnCap[I][1])=UpCase(Chr(E.Key))Then R:=MsgBtnCmd[I];
   End;
   evDown:Begin
    If GDlgCloseHit(L,E.X,E.Y)Then R:=Cancel;
    For I:=1 to MsgBtnN do If GuIn(E.X,E.Y,MsgBtnX1[I],MsgBtnY,MsgBtnX2[I],MsgBtnY+20)Then Begin
     MsgFocus:=I;
     GuBegin;
     GuButton(MsgBtnX1[I],MsgBtnY,MsgBtnX2[I],MsgBtnY+20,MsgBtnCap[I],True,True);
     GuEnd;
     Repeat
      GuWait(E);
     Until(E.What=evUp)or(E.What=evKey);
     If(E.What=evKey)or GuIn(E.X,E.Y,MsgBtnX1[I],MsgBtnY,MsgBtnX2[I],MsgBtnY+20)Then R:=MsgBtnCmd[I];
    End;
   End;
  End;
  If R=0 Then Begin
   GuBegin;
   MsgPaint(L);
   GuEnd;
  End;
 Until R<>0;
 GDlgPop;
 GMsgBox:=R;
End;

Procedure GInfo(Const Text:String);
Begin
 GMsgBox('PMETER',Text,mbOk);
End;

Procedure GError(Const Text:String);
Begin
 GMsgBox('Erreur',Text,mbOk);
End;

{ --- Formulaires en boite de dialogue --------------------------------- }

Procedure DlgBegin;
Begin
 If DlgNode=NIL Then DlgNode:=GNew(nkDialog);
 FreeItems(DlgNode^.Props);
 GFormReset(DlgForm,DlgNode);
End;

Function DlgVal(Const Key:String):String;
Begin
 DlgVal:=GGet(DlgNode,Key);
End;

Procedure DlgSet(Const Key,Value:String);
Begin
 GSet(DlgNode,Key,Value);
End;

Function DlgBool(Const Key:String):Boolean;
Begin
 DlgBool:=StrToBool(DlgVal(Key),False);
End;

Procedure DlgButtons(Const Ok:String);
Begin
 GAddField(DlgForm,fkButton,Ok,'',IStr(cmOk));
 GAddField(DlgForm,fkButton,'Annuler','',IStr(cmCancel));
End;

Procedure FormDlgPaint(L:Integer);
Begin
 GuWindow(DlgX1[L],DlgY1[L],DlgX2[L],DlgY2[L],DlgTitle[L]);
 GFormDraw(DlgForm);
End;

 { Prochain champ avec rebouclage }
Procedure GFormCycle(F:PForm;Dir:Integer);
Begin
 If Not GFormNext(F,Dir)Then Begin
  GFormBlur(F);
  GFormNext(F,Dir);
 End;
End;

 { Execute le formulaire DlgForm (deja rempli). Retourne la commande
   du bouton choisi (cmOk, cmCancel ou autre). }
Function GDlgForm(Const Title:String;W:Integer):Word;
Var
 L,H,I:Integer;
 E:TGEvent;
 R:LongInt;
 Res:Word;
Begin
 If W>GuW-16 Then W:=GuW-16;
 GFormLayout(DlgForm,0,0,W-8,30000);
 H:=DlgForm^.Bottom+30;
 L:=GDlgPush(dkForm,W,H,Fr(Title));
 GFormLayout(DlgForm,DlgX1[L]+4,DlgY1[L]+24,DlgX2[L]-4,DlgY2[L]-4);
 GuBegin;
 FormDlgPaint(L);
 GuEnd;
 DlgForm^.Focus:=0;
 GFormNext(DlgForm,1);
 Res:=0;
 Repeat
  GuWait(E);
  R:=frNone;
  Case E.What of
   evKey:Case E.Key of
    kbClosed,kbEsc:Res:=cmCancel;
    kbTab:If(E.Shift and ssShift)<>0 Then GFormCycle(DlgForm,-1)
                                     Else GFormCycle(DlgForm,1);
    kbShiftTab:GFormCycle(DlgForm,-1);
    Else Begin
     R:=GFormKey(DlgForm,E.Key,E.Shift);
     If(R=frNone)and((E.Key=kbUp)or(E.Key=kbDown))Then Begin
      I:=DlgForm^.Focus;
      If(I>0)and(DlgForm^.F[I].Kind<>fkMemo)Then Begin
       If E.Key=kbUp Then GFormCycle(DlgForm,-1)
                     Else GFormCycle(DlgForm,1);
      End;
     End;
    End;
   End;
   evDown:Begin
    If GDlgCloseHit(L,E.X,E.Y)Then Res:=cmCancel
                              Else R:=GFormMouse(DlgForm,E);
   End;
  End;
  If R=frAccept Then Res:=cmOk Else
  If R>=frCmd Then Res:=R-frCmd;
 Until Res<>0;
 GFormBlur(DlgForm);
 MemoFree;
 GDlgPop;
 GDlgForm:=Res;
End;

Function GInputBox(Const Title,Prompt:String;Var S:String):Boolean;
Begin
 DlgBegin;
 DlgSet('VALUE',S);
 GAddField(DlgForm,fkText,Prompt,'VALUE','');
 DlgButtons('OK');
 GInputBox:=False;
 If GDlgForm(Title,440)=cmOk Then Begin
  S:=DlgVal('VALUE');
  GInputBox:=True;
 End;
End;

{ --- Selection de fichiers ------------------------------------------- }

Function GTempDir:String;
Var
 S:String;
Begin
 S:=GetEnv('TEMP');
 If S=''Then S:=GetEnv('TMP');
 {$IFDEF UNIX}
 If S=''Then S:='/tmp';
 {$ENDIF}
 If S=''Then GetDir(0,S);
 If(S<>'')and(S[Length(S)]<>GDirSep)Then S:=S+GDirSep;
 GTempDir:=S;
End;

Function GIsSep(C:Char):Boolean;
Begin
 GIsSep:=(C='/')or(C='\');
End;

Function GDirOf(Const Path:String):String;
Var
 I:Integer;
Begin
 I:=Length(Path);
 While(I>0)and Not GIsSep(Path[I])and(Path[I]<>':')do Dec(I);
 GDirOf:=Copy(Path,1,I);
End;

Function GNameOf(Const Path:String):String;
Begin
 GNameOf:=Copy(Path,Length(GDirOf(Path))+1,255);
End;

Function GExtOf(Const Path:String):String;
Var
 N:String;
 I:Integer;
Begin
 N:=GNameOf(Path);
 I:=Length(N);
 While(I>0)and(N[I]<>'.')do Dec(I);
 If I=0 Then GExtOf:=''
        Else GExtOf:=UpStr(Copy(N,I+1,255));
End;

Function GFileExists(Const Path:String):Boolean;
Var
 SR:SearchRec;
Begin
 FindFirst(Path,AnyFile-Directory-VolumeID,SR);
 GFileExists:=DosError=0;
 {$IFDEF FPC}
 FindClose(SR);
 {$ENDIF}
End;

Function GDirExists(Path:String):Boolean;
Var
 SR:SearchRec;
Begin
 GDirExists:=False;
 While(Length(Path)>1)and GIsSep(Path[Length(Path)])and(Path[Length(Path)-1]<>':')do Dec(Path[0]);
 If Path=''Then Exit;
 If(Length(Path)<=3)and(Pos(':',Path)=2)Then Begin
  GDirExists:=True;
  Exit;
 End;
 If(Path=GDirSep)Then Begin
  GDirExists:=True;
  Exit;
 End;
 FindFirst(Path,Directory,SR);
 If DosError=0 Then GDirExists:=(SR.Attr and Directory)<>0;
 {$IFDEF FPC}
 FindClose(SR);
 {$ENDIF}
End;

Function GFullPath(Const S:String):String;
Var
 R:String;
Begin
 R:=FExpand(S);
 GFullPath:=R;
End;

Function FilterMatch(Const Name:String):Boolean;
Var
 E,F:String;
 I:Integer;
Begin
 FilterMatch:=True;
 If(FFilter='')or(FFilter='*')or(FFilter='*.*')Then Exit;
 E:=GExtOf(Name);
 For I:=1 to FieldCount(FFilter,';')do Begin
  F:=UpStr(Trim(FieldOf(FFilter,';',I)));
  If Copy(F,1,2)='*.'Then Delete(F,1,2);
  If(F='*')or(F=E)Then Exit;
 End;
 FilterMatch:=False;
End;

Procedure FileFree;
Var
 I:Integer;
Begin
 For I:=1 to FEntN do FreePStr(FEnt[I]);
 FEntN:=0;
End;

Function FileLess(A,B:Integer):Boolean;
Begin
 If FEntDir[A]<>FEntDir[B]Then FileLess:=FEntDir[A]
                          Else FileLess:=UpStr(PS(FEnt[A]))<UpStr(PS(FEnt[B]));
End;

Procedure FileLoad;
Var
 SR:SearchRec;
 I,J:Integer;
 P:PStr;
 D:Boolean;
 Z:LongInt;
Begin
 FileFree;
 {$IFDEF UNIX}
 FindFirst(FDir+'*',AnyFile,SR);
 {$ELSE}
 FindFirst(FDir+'*.*',AnyFile,SR);
 {$ENDIF}
 While(DosError=0)and(FEntN<MaxFEnt)do Begin
  If(SR.Name<>'.')and((SR.Attr and VolumeID)=0)Then Begin
   D:=(SR.Attr and Directory)<>0;
   If(SR.Name='..')and((Length(FDir)<=1)or((Length(FDir)<=3)and(Pos(':',FDir)=2)))Then
   Else
   If D or FilterMatch(SR.Name)Then Begin
    {$IFDEF UNIX}
    If D or(SR.Name[1]<>'.')Then
    {$ENDIF}
    Begin
     Inc(FEntN);
     FEnt[FEntN]:=NewPStr(SR.Name);
     FEntDir[FEntN]:=D;
     FEntSize[FEntN]:=SR.Size;
    End;
   End;
  End;
  FindNext(SR);
 End;
 {$IFDEF FPC}
 FindClose(SR);
 {$ENDIF}
  { Tri par insertion : dossiers d'abord }
 For I:=2 to FEntN do Begin
  J:=I;
  While(J>1)and FileLess(J,J-1)do Begin
   P:=FEnt[J];
   FEnt[J]:=FEnt[J-1];
   FEnt[J-1]:=P;
   D:=FEntDir[J];
   FEntDir[J]:=FEntDir[J-1];
   FEntDir[J-1]:=D;
   Z:=FEntSize[J];
   FEntSize[J]:=FEntSize[J-1];
   FEntSize[J-1]:=Z;
   Dec(J);
  End;
 End;
 FSel:=0;
 FTop:=1;
End;

Function FileRows:Integer;
Begin
 FileRows:=(FLY2-FLY1-4)div GuRowH;
End;

Procedure FileDrawList;
Var
 R,I,Y:Integer;
 S,Z:String;
 Fg:Byte;
Begin
 GuBegin;
 GuField(FLX1,FLY1,FLX2,FLY2,ucWhite);
 For R:=0 to FileRows-1 do Begin
  I:=FTop+R;
  If I>FEntN Then Break;
  Y:=FLY1+2+R*GuRowH;
  Fg:=ucBlack;
  If I=FSel Then Begin
   If FListFocus Then Begin
    GuBar(FLX1+1,Y,FLX2-14,Y+GuRowH-1,ucBlue);
    Fg:=ucWhite;
   End
    Else
   GuBar(FLX1+1,Y,FLX2-14,Y+GuRowH-1,ucLight);
  End;
  S:=PS(FEnt[I]);
  If FEntDir[I]Then Begin
   GuBar(FLX1+5,Y+4,FLX1+15,Y+11,ucYellow);
   GuBar(FLX1+5,Y+2,FLX1+9,Y+4,ucYellow);
   GuRect(FLX1+5,Y+4,FLX1+15,Y+11,ucBrown);
   If S='..'Then Z:=Fr('<PARENT>')
            Else Z:=Fr('<DOSSIER>');
  End
   Else
  Begin
   GuRect(FLX1+6,Y+2,FLX1+14,Y+12,ucDark);
   GuLine(FLX1+8,Y+5,FLX1+12,Y+5,ucDark);
   GuLine(FLX1+8,Y+8,FLX1+12,Y+8,ucDark);
   If FEntSize[I]>=10240 Then Z:=IStr(FEntSize[I]div 1024)+' Ko'
                         Else Z:=IStr(FEntSize[I]);
  End;
  GuTextFit(FLX1+20,Y+3,FLX2-FLX1-40-Length(Z)*8,S,Fg);
  GuText(FLX2-18-Length(Z)*8,Y+3,Z,Fg);
 End;
 If FEntN=0 Then GuText(FLX1+8,FLY1+6,Fr('(Aucun fichier)'),ucDark);
 GuScrollBar(FLX2-12,FLY1,FLX2,FLY2,FTop-1,FileRows,MaxL(FEntN,1));
 GuEnd;
End;

Procedure FilePaint(L:Integer);
Begin
 GuWindow(DlgX1[L],DlgY1[L],DlgX2[L],DlgY2[L],DlgTitle[L]);
 GuText(DlgX1[L]+10,DlgY1[L]+30,'Dossier :',ucBlack);
 GuField(DlgX1[L]+90,DlgY1[L]+26,DlgX2[L]-10,DlgY1[L]+41,ucLight);
 GuTextFit(DlgX1[L]+94,DlgY1[L]+30,DlgX2[L]-DlgX1[L]-108,FDir,ucBlack);
 FileDrawList;
 GFormDraw(FileForm);
End;

Procedure FileEnsure;
Var
 R:Integer;
Begin
 R:=FileRows;
 If FSel<1 Then FSel:=MinL(1,FEntN);
 If FSel>FEntN Then FSel:=FEntN;
 If(FSel>0)and(FSel<FTop)Then FTop:=FSel;
 If FSel>FTop+R-1 Then FTop:=FSel-R+1;
 If FTop>FEntN-R+1 Then FTop:=FEntN-R+1;
 If FTop<1 Then FTop:=1;
End;

Procedure FileSetName(Const S:String);
Begin
 GSet(FileNode,'NAME',S);
 If(EdForm=FileForm)and(FileForm^.Focus=1)Then Begin
  EdBuf:=S;
  EdPos:=Length(S);
  EdAnc:=-1;
  EdEnsure;
 End;
 GFieldDraw(FileForm,1);
End;

Procedure FileChDir(Const D:String);
Var
 S:String;
Begin
 S:=D;
 If S='..'Then Begin
  S:=FDir;
  If(Length(S)>1)and GIsSep(S[Length(S)])Then Dec(S[0]);
  S:=GDirOf(S);
  If S=''Then S:=FDir;
 End
  Else
 If Not((Length(S)>0)and(GIsSep(S[1])or(Pos(':',S)=2)))Then S:=FDir+S;
 S:=GFullPath(S);
 If(S<>'')and Not GIsSep(S[Length(S)])Then S:=S+GDirSep;
 FDir:=S;
 FileLoad;
 FileEnsure;
End;

Function GFileDialog(Const Title,Filter:String;Save:Boolean;Var Name:String):Boolean;
Var
 L,I,J,R,W,H:Integer;
 E:TGEvent;
 Res:LongInt;
 S,Flt,LastFlt,Ext,DefExt,Opt:String;
 Done,Accept:Boolean;

 Function TryAccept:Boolean;
 Var
  N:String;
 Begin
  TryAccept:=False;
  N:=Trim(GGet(FileNode,'NAME'));
  If N=''Then Begin
   If(FSel>0)and FEntDir[FSel]Then Begin
    FileChDir(PS(FEnt[FSel]));
    GuBegin;
    FilePaint(L);
    GuEnd;
   End;
   Exit;
  End;
  If(Pos('*',N)>0)or(Pos('?',N)>0)Then Begin
   FFilter:=GNameOf(N);
   If GDirOf(N)<>''Then FileChDir(GDirOf(N))
                   Else FileLoad;
   FileSetName('');
   GuBegin;
   FilePaint(L);
   GuEnd;
   Exit;
  End;
  If Not((Length(N)>0)and(GIsSep(N[1])or(Pos(':',N)=2)))Then N:=FDir+N;
  If GDirExists(N)Then Begin
   FileChDir(N);
   FileSetName('');
   GuBegin;
   FilePaint(L);
   GuEnd;
   Exit;
  End;
  N:=GFullPath(N);
  If Save and(GExtOf(N)='')and(DefExt<>'')Then N:=N+'.'+LoStr(DefExt);
  If Save Then Begin
   If GFileExists(N)Then
    If GMsgBox('Enregistrer','Le fichier '+N+' existe de~ja`.|Voulez-vous le remplacer ?',mbYesNo)<>cmYes Then Exit;
  End
   Else
  If Not GFileExists(N)Then Begin
   GError('Fichier introuvable :|'+N);
   Exit;
  End;
  Name:=N;
  TryAccept:=True;
 End;

 Procedure PickSel;
 Begin
  If(FSel>0)and(FSel<=FEntN)and Not FEntDir[FSel]Then FileSetName(PS(FEnt[FSel]));
 End;

Begin
 GFileDialog:=False;
 If FileNode=NIL Then FileNode:=GNew(nkDialog);
 FreeItems(FileNode^.Props);
  { Filtres }
 Flt:='';
 DefExt:='';
 If Filter<>''Then Begin
  For I:=1 to FieldCount(Filter,';')do Begin
   Ext:=UpStr(Trim(FieldOf(Filter,';',I)));
   If DefExt=''Then DefExt:=Ext;
   If Flt<>''Then Flt:=Flt+';';
   Flt:=Flt+'*.'+Ext;
  End;
  S:='';
  For I:=1 to FieldCount(Filter,';')do Begin
   If S<>''Then S:=S+', ';
   S:=S+'*.'+LoStr(Trim(FieldOf(Filter,';',I)));
  End;
  Opt:=Flt+'=Fichiers '+S+'|*=Tous les fichiers (*.*)';
 End
  Else
 Opt:='*=Tous les fichiers (*.*)';
 If Flt=''Then Flt:='*';
 FFilter:=Flt;
  { Dossier initial }
 S:=Name;
 If S<>''Then S:=GFullPath(S);
 If(S<>'')and GDirExists(S)Then Begin
  FDir:=S;
  S:='';
 End
  Else
 If GDirOf(S)<>''Then Begin
  FDir:=GDirOf(S);
  S:=GNameOf(S);
 End
  Else
 GetDir(0,FDir);
 If(FDir<>'')and Not GIsSep(FDir[Length(FDir)])Then FDir:=FDir+GDirSep;
 If Not GDirExists(FDir)Then Begin
  GetDir(0,FDir);
  If(FDir<>'')and Not GIsSep(FDir[Length(FDir)])Then FDir:=FDir+GDirSep;
 End;
 GSet(FileNode,'NAME',S);
 GSet(FileNode,'FILTER',Flt);
 LastFlt:=Flt;
 GFormReset(FileForm,FileNode);
 GAddField(FileForm,fkText,'Nom du fichier','NAME','');
 GAddField(FileForm,fkCombo,'Type','FILTER',Opt);
 If Save Then GAddField(FileForm,fkButton,'Enregistrer','',IStr(cmOk))
         Else GAddField(FileForm,fkButton,'Ouvrir','',IStr(cmOk));
 GAddField(FileForm,fkButton,'Annuler','',IStr(cmCancel));
 GAddField(FileForm,fkButton,'Dossier parent','',IStr(cmBrowse));
 W:=MinL(GuW-16,600);
 H:=MinL(GuH-16,440);
 L:=GDlgPush(dkFile,W,H,Fr(Title));
 FLX1:=DlgX1[L]+10;
 FLY1:=DlgY1[L]+48;
 FLX2:=DlgX2[L]-10;
 FLY2:=DlgY2[L]-84;
 GFormLayout(FileForm,DlgX1[L]+4,FLY2+4,DlgX2[L]-4,DlgY2[L]-4);
 FileLoad;
  { Selection du fichier courant dans la liste }
 For I:=1 to FEntN do If(S<>'')and(UpStr(PS(FEnt[I]))=UpStr(S))Then FSel:=I;
 FileEnsure;
 FListFocus:=False;
 GuBegin;
 FilePaint(L);
 GuEnd;
 FileForm^.Focus:=0;
 GFormFocus(FileForm,1);
 Done:=False;
 Accept:=False;
 Repeat
  GuWait(E);
  Res:=frNone;
  Case E.What of
   evKey:Begin
    If(E.Key=kbClosed)or(E.Key=kbEsc)Then Done:=True Else
    If(E.Key=kbTab)or(E.Key=kbShiftTab)Then Begin
     If FListFocus Then Begin
      FListFocus:=False;
      FileDrawList;
      FileForm^.Focus:=0;
      If(E.Key=kbShiftTab)or((E.Shift and ssShift)<>0)Then GFormFocus(FileForm,FileForm^.N)
                                                     Else GFormFocus(FileForm,1);
     End
      Else
     Begin
      If(E.Key=kbShiftTab)or((E.Shift and ssShift)<>0)Then J:=-1
                                                     Else J:=1;
      If Not GFormNext(FileForm,J)Then Begin
       GFormBlur(FileForm);
       FListFocus:=True;
       FileEnsure;
       FileDrawList;
      End;
     End;
    End
     Else
    If FListFocus Then Begin
     R:=FileRows;
     Case E.Key of
      kbUp:Dec(FSel);
      kbDown:Inc(FSel);
      kbPgUp:Dec(FSel,R);
      kbPgDn:Inc(FSel,R);
      kbHome:FSel:=1;
      kbEnd:FSel:=FEntN;
      kbBack:Begin
       FileChDir('..');
       GuBegin;
       FilePaint(L);
       GuEnd;
      End;
      kbEnter:If(FSel>0)and FEntDir[FSel]Then Begin
       FileChDir(PS(FEnt[FSel]));
       GuBegin;
       FilePaint(L);
       GuEnd;
      End
       Else
      If FSel>0 Then Begin
       PickSel;
       If TryAccept Then Begin
        Accept:=True;
        Done:=True;
       End;
      End;
      Else If(E.Key>32)and(E.Key<256)Then Begin
       For I:=1 to FEntN do Begin
        J:=(FSel+I-1)mod FEntN+1;
        If UpCase(PS(FEnt[J])[1])=UpCase(Chr(E.Key))Then Begin
         FSel:=J;
         Break;
        End;
       End;
      End;
     End;
     FileEnsure;
     If(E.Key=kbUp)or(E.Key=kbDown)or(E.Key=kbPgUp)or(E.Key=kbPgDn)or(E.Key=kbHome)or(E.Key=kbEnd)Then PickSel;
     If Not Done Then FileDrawList;
    End
     Else
    Res:=GFormKey(FileForm,E.Key,E.Shift);
   End;
   evDown:Begin
    If GDlgCloseHit(L,E.X,E.Y)Then Done:=True Else
    If GuIn(E.X,E.Y,FLX1,FLY1,FLX2,FLY2)Then Begin
     If Not FListFocus Then Begin
      GFormBlur(FileForm);
      FListFocus:=True;
     End;
     R:=FileRows;
     If E.X>=FLX2-12 Then Begin
      Case GuScrollHit(FLX2-12,FLY1,FLX2,FLY2,E.Y,FTop-1,R,MaxL(FEntN,1))of
       1:Dec(FTop);
       2:Dec(FTop,R);
       4:Inc(FTop,R);
       5:Inc(FTop);
       3:FTop:=GuScrollPos(FLY1,FLY2,12,E.Y,R,MaxL(FEntN,1))+1;
      End;
      If FTop>FEntN-R+1 Then FTop:=FEntN-R+1;
      If FTop<1 Then FTop:=1;
     End
      Else
     Begin
      I:=FTop+(E.Y-FLY1-2)div GuRowH;
      If(I>=1)and(I<=FEntN)Then Begin
       FSel:=I;
       If E.Dbl Then Begin
        If FEntDir[I]Then Begin
         FileChDir(PS(FEnt[I]));
         GuBegin;
         FilePaint(L);
         GuEnd;
        End
         Else
        Begin
         PickSel;
         If TryAccept Then Begin
          Accept:=True;
          Done:=True;
         End;
        End;
       End
        Else
       PickSel;
      End;
     End;
     If Not Done Then FileDrawList;
    End
     Else
    Begin
     If FListFocus Then Begin
      FListFocus:=False;
      FileDrawList;
     End;
     Res:=GFormMouse(FileForm,E);
    End;
   End;
  End;
  If Not Done Then Begin
   If Res=frAccept Then Res:=frCmd+cmOk;
   If Res>=frCmd Then Case Res-frCmd of
    cmOk:If TryAccept Then Begin
     Accept:=True;
     Done:=True;
    End;
    cmCancel:Done:=True;
    cmBrowse:Begin
     FileChDir('..');
     GuBegin;
     FilePaint(L);
     GuEnd;
    End;
   End;
   If Not Done and(GGet(FileNode,'FILTER')<>LastFlt)Then Begin
    LastFlt:=GGet(FileNode,'FILTER');
    FFilter:=LastFlt;
    FileLoad;
    FileEnsure;
    FileDrawList;
   End;
  End;
 Until Done;
 GFormBlur(FileForm);
 FileFree;
 GDlgPop;
 GFileDialog:=Accept;
End;

{ --- Visionneuse de texte --------------------------------------------- }

Procedure VwFree;
Var
 I:LongInt;
Begin
 For I:=1 to VwN do FreePStr(VwL[I]);
 VwN:=0;
End;

Procedure VwLoad(Const FileName:String);
Var
 F:Text;
 S:String;
Begin
 VwFree;
 VwTrunc:=False;
 Assign(F,FileName);
 {$I-}Reset(F);{$I+}
 If IOResult<>0 Then Exit;
 While Not EOF(F)do Begin
  ReadLn(F,S);
  If VwN>=MaxView Then Begin
   VwTrunc:=True;
   Break;
  End;
  Inc(VwN);
  VwL[VwN]:=NewPStr(S);
 End;
 Close(F);
End;

Function VwRows:Integer;
Begin
 VwRows:=(VwY2-VwY1-4)div 11;
End;

Function VwCols:Integer;
Begin
 VwCols:=(VwX2-VwX1-20)div 8;
End;

Procedure VwDrawText;
Var
 R:LongInt;
 I:LongInt;
 S:String;
Begin
 GuBegin;
 GuField(VwX1,VwY1,VwX2,VwY2,ucWhite);
 For R:=0 to VwRows-1 do Begin
  I:=VwTop+R;
  If I>VwN Then Break;
  S:=PS(VwL[I]);
  S:=Copy(S,VwLeft+1,VwCols);
  If(VwFind<>'')and(Pos(UpStr(VwFind),UpStr(PS(VwL[I])))>0)Then
   GuBar(VwX1+1,VwY1+2+R*11,VwX2-14,VwY1+12+R*11,ucYellow);
  GuText(VwX1+4,VwY1+4+R*11,S,ucBlack);
 End;
 GuScrollBar(VwX2-12,VwY1,VwX2,VwY2,VwTop-1,VwRows,MaxL(VwN,1));
 GuEnd;
End;

Procedure VwPaint(L:Integer);
Var
 S:String;
Begin
 GuWindow(DlgX1[L],DlgY1[L],DlgX2[L],DlgY2[L],DlgTitle[L]);
 VwDrawText;
 GuButton(VwBtnX[1],DlgY2[L]-28,VwBtnX[1]+111,DlgY2[L]-8,Fr('Copier tout'),False,True);
 GuButton(VwBtnX[2],DlgY2[L]-28,VwBtnX[2]+111,DlgY2[L]-8,Fr('Enregistrer...'),False,True);
 GuButton(VwBtnX[3],DlgY2[L]-28,VwBtnX[3]+111,DlgY2[L]-8,Fr('Fermer'),False,True);
 S:=IStr(VwN)+' ligne(s)';
 If VwTrunc Then S:=S+Fr(' (tronque~)');
 GuText(DlgX1[L]+12,DlgY2[L]-22,S,ucDark);
End;

Procedure GViewFile(Const Title,FileName:String);
Var
 L,I,R:Integer;
 E:TGEvent;
 Done:Boolean;
 S:String;
 F:Text;
 J:LongInt;
 Clip:PItem;

 Procedure FindNext_;
 Var
  K:LongInt;
 Begin
  If VwFind=''Then Exit;
  For K:=VwTop+1 to VwN do If Pos(UpStr(VwFind),UpStr(PS(VwL[K])))>0 Then Begin
   VwTop:=K;
   Exit;
  End;
  For K:=1 to VwTop do If Pos(UpStr(VwFind),UpStr(PS(VwL[K])))>0 Then Begin
   VwTop:=K;
   Exit;
  End;
 End;

 Procedure Clamp;
 Begin
  If VwTop>VwN-VwRows+1 Then VwTop:=VwN-VwRows+1;
  If VwTop<1 Then VwTop:=1;
  If VwLeft<0 Then VwLeft:=0;
  If VwLeft>200 Then VwLeft:=200;
 End;

 Procedure DoCmd(B:Integer);
 Var
  J:LongInt;
 Begin
  Case B of
   1:Begin
    Clip:=NIL;
    For J:=1 to VwN do AddItem(Clip,0,PS(VwL[J]),'','','',0);
    ClipSetLines(Clip);
    FreeItems(Clip);
   End;
   2:Begin
    S:='rapport.txt';
    If GFileDialog('Enregistrer sous','TXT;LOG',True,S)Then Begin
     Assign(F,S);
     {$I-}Rewrite(F);{$I+}
     If IOResult=0 Then Begin
      For J:=1 to VwN do WriteLn(F,PS(VwL[J]));
      Close(F);
     End
      Else
     GError('Impossible de cre~er le fichier '+S);
    End;
   End;
   3:Done:=True;
  End;
 End;

Begin
 VwLoad(FileName);
 VwTop:=1;
 VwLeft:=0;
 VwFind:='';
 L:=GDlgPush(dkText,GuW-24,GuH-24,Fr(Title));
 VwX1:=DlgX1[L]+8;
 VwY1:=DlgY1[L]+26;
 VwX2:=DlgX2[L]-8;
 VwY2:=DlgY2[L]-36;
 For I:=1 to 3 do VwBtnX[I]:=DlgX2[L]-8-(4-I)*120+8;
 GuBegin;
 VwPaint(L);
 GuEnd;
 Done:=False;
 Repeat
  GuWait(E);
  R:=VwRows;
  Case E.What of
   evKey:Case E.Key of
    kbClosed,kbEsc,kbEnter:Done:=True;
    kbUp:Dec(VwTop);
    kbDown:Inc(VwTop);
    kbPgUp:Dec(VwTop,R);
    kbPgDn:Inc(VwTop,R);
    kbHome,kbCtrlHome,kbCtrlPgUp:Begin
     VwTop:=1;
     VwLeft:=0;
    End;
    kbEnd,kbCtrlEnd,kbCtrlPgDn:VwTop:=VwN;
    kbLeft:Dec(VwLeft,8);
    kbRight:Inc(VwLeft,8);
    3:DoCmd(1);
    19:DoCmd(2);
    6:Begin
     S:=VwFind;
     If GInputBox('Rechercher','Texte a` rechercher',S)Then Begin
      VwFind:=S;
      FindNext_;
     End;
    End;
    kbF3:FindNext_;
   End;
   evDown:Begin
    If GDlgCloseHit(L,E.X,E.Y)Then Done:=True Else
    If GuIn(E.X,E.Y,VwX2-12,VwY1,VwX2,VwY2)Then Begin
     Case GuScrollHit(VwX2-12,VwY1,VwX2,VwY2,E.Y,VwTop-1,R,MaxL(VwN,1))of
      1:Dec(VwTop);
      2:Dec(VwTop,R);
      4:Inc(VwTop,R);
      5:Inc(VwTop);
      3:VwTop:=GuScrollPos(VwY1,VwY2,12,E.Y,R,MaxL(VwN,1))+1;
     End;
    End
     Else
    For I:=1 to 3 do If GuIn(E.X,E.Y,VwBtnX[I],DlgY2[L]-28,VwBtnX[I]+111,DlgY2[L]-8)Then DoCmd(I);
   End;
  End;
  If Not Done Then Begin
   Clamp;
   GuBegin;
   If E.What=evDown Then VwPaint(L)
                    Else VwDrawText;
   GuEnd;
  End;
 Until Done;
 VwFree;
 GDlgPop;
End;

{ --- Capture des sorties texte du moteur ----------------------------- }

Var
 GLogPath,GCapPath:String;
 GLogOk:Boolean;

Procedure GCapBegin;
Begin
 GCapPath:=GTempDir+'pmgcap.txt';
 {$I-}Close(Output);{$I+}
 If IOResult<>0 Then;
 Assign(Output,GCapPath);
 {$I-}Rewrite(Output);{$I+}
 If IOResult<>0 Then;
End;

Procedure GCapEnd;
Begin
 {$I-}Close(Output);{$I+}
 If IOResult<>0 Then;
 Assign(Output,GLogPath);
 {$I-}Append(Output);{$I+}
 If IOResult<>0 Then Begin
  {$I-}Rewrite(Output);{$I+}
  If IOResult<>0 Then;
 End;
End;

 { Affiche la sortie capturee }
Procedure GCapShow(Const Title:String);
Begin
 GViewFile(Title,GCapPath);
End;

{ --- Graphiques plein ecran ------------------------------------------- }

Procedure GChartCell(K,X1,Y1,X2,Y2:Integer;Detail:Boolean);
Begin
 GrBackend:=gbBgi;
 GrCW:=8;
 GrCH:=10;
 PrepChart(K,MaxL((X2-X1)div 6,10),Detail);
 DrawChart(X1,Y1,X2-X1+1,Y2-Y1+1);
End;

Procedure ChartPaint(L:Integer);
Var
 K,C,R,CW,CH,X,Y:Integer;
 S:String;
Begin
 GuBar(0,0,GuW-1,GuH-1,ucWhite);
 GuBar(0,0,GuW-1,17,ucBlue);
 If ChZoom=0 Then S:=Fr('Graphiques - 1 a` 6 : agrandir un graphique, E~chap : fermer')
             Else S:=Fr(ChartName[ChZoom]+' - Gauche/Droite : graphique pre~ce~dent/suivant, 0 : tous, E~chap : fermer');
 GuTextFit(6,5,GuW-30,S,ucWhite);
 GuButton(GuW-17,2,GuW-4,15,'',False,True);
 GuLine(GuW-14,5,GuW-7,12,ucBlack);
 GuLine(GuW-14,12,GuW-7,5,ucBlack);
 If ChZoom>0 Then GChartCell(ChZoom,4,22,GuW-5,GuH-5,True)
  Else
 Begin
  If GuW>=GuH Then C:=3
              Else C:=2;
  R:=(gkLast+C-1)div C;
  CW:=(GuW-4)div C;
  CH:=(GuH-22)div R;
  For K:=1 to gkLast do Begin
   X:=2+((K-1)mod C)*CW;
   Y:=20+((K-1)div C)*CH;
   GChartCell(K,X+2,Y+2,X+CW-3,Y+CH-3,False);
   GuRect(X+1,Y+1,X+CW-2,Y+CH-2,ucLight);
   GuText(X+6,Y+CH-14,IStr(K),ucDark);
  End;
 End;
End;

Procedure GChartLoop(L:Integer);
Var
 C,R,CW,CH,K:Integer;
 E:TGEvent;
 Done:Boolean;
Begin
 GuBegin;
 ChartPaint(L);
 GuEnd;
 Done:=False;
 Repeat
  GuWait(E);
  K:=-1;
  Case E.What of
   evKey:Case E.Key of
    kbClosed,kbEsc,kbEnter:Done:=True;
    Ord('0'),kbHome:K:=0;
    Ord('1')..Ord('6'):K:=E.Key-Ord('0');
    kbRight,kbDown,kbPgDn,32:Begin
     K:=ChZoom+1;
     If K>gkLast Then K:=1;
    End;
    kbLeft,kbUp,kbPgUp:Begin
     K:=ChZoom-1;
     If K<1 Then K:=gkLast;
    End;
   End;
   evDown:If GuIn(E.X,E.Y,GuW-17,2,GuW-4,15)Then Done:=True Else
    If ChZoom>0 Then K:=0
     Else
    Begin
     If GuW>=GuH Then C:=3
                 Else C:=2;
     R:=(gkLast+C-1)div C;
     CW:=(GuW-4)div C;
     CH:=(GuH-22)div R;
     If E.Y>=20 Then Begin
      K:=((E.X-2)div CW)+((E.Y-20)div CH)*C+1;
      If(K<1)or(K>gkLast)Then K:=-1;
     End;
    End;
  End;
  If(K>=0)and Not Done Then Begin
   ChZoom:=K;
   GuBegin;
   ChartPaint(L);
   GuEnd;
  End;
 Until Done;
End;

Procedure GChartScreen(First:Integer);
Var
 L:Integer;
Begin
 If Not HaveResults or(SampleCount=0)Then Begin
  GInfo('Aucun re~sultat a` afficher : de~marrez d''abord le test.');
  Exit;
 End;
 ChZoom:=First;
 L:=GDlgPush(dkChart,GuW,GuH,'');
 GChartLoop(L);
 GDlgPop;
End;

 { Graphiques demandes depuis la ligne de commande (/GRAPH) }
Procedure GuiShowCharts;
Begin
 If GuiActive Then Begin
  GChartScreen(0);
  Exit;
 End;
 If Not GuOpen Then Begin
  PrintConsoleCharts;
  Exit;
 End;
 ChZoom:=0;
 GChartLoop(0);
 GuCloseGraph;
End;

{ --- Redessin de la pile des boites ---------------------------------- }

Procedure GDlgPaint(L:Integer);
Begin
 Case DlgK[L]of
  dkMsg:MsgPaint(L);
  dkForm:FormDlgPaint(L);
  dkFile:FilePaint(L);
  dkText:VwPaint(L);
  dkChart:ChartPaint(L);
 End;
End;

Procedure GDlgPaintAll;
Var
 L:Integer;
Begin
 For L:=1 to DlgN do GDlgPaint(L);
End;

{ -------------------------------------------------------------------
  Interface graphique : commandes, annulation, presse-papiers,
  execution du test et boucle principale
  ------------------------------------------------------------------- }

Const
 {$IFDEF FPC}
 MaxUndo=40;
 {$ELSE}
 MaxUndo=6;
 {$ENDIF}
 MaxRecent=6;

Var
 GUndoT,GRedoT:Array[1..MaxUndo] of PGNode;
 GUndoS,GRedoS:Array[1..MaxUndo] of Integer;
 GUndoN,GRedoN:Integer;
 GRecent:Array[1..MaxRecent] of String;
 GRecentN:Integer;
 GQuit:Boolean;
 GFindText:String;
 GFindCase:Boolean;
 GLastRefresh:Real;
 GPumpBusy:Boolean;
 GSaveOvThreads,GSaveOvLoops,GSaveOvRampUp,GSaveOvDuration:LongInt;
 GUserNoTimers:Boolean;
 GDragNode:PGNode;
 GDragX,GDragY:Integer;
 GDragging:Boolean;

{ --- Annulation (copies completes de l'arbre) ------------------------- }

Procedure GStackPush(Var T:Array of PGNode;Var S:Array of Integer;Var N:Integer;Node:PGNode;Sel:Integer);
Var
 I:Integer;
Begin
 If N>=MaxUndo Then Begin
  GFree(T[0]);
  For I:=0 to N-2 do Begin
   T[I]:=T[I+1];
   S[I]:=S[I+1];
  End;
  Dec(N);
 End;
 T[N]:=Node;
 S[N]:=Sel;
 Inc(N);
End;

Procedure GStackClear(Var T:Array of PGNode;Var N:Integer);
Var
 I:Integer;
Begin
 For I:=0 to N-1 do GFree(T[I]);
 N:=0;
End;

Procedure GUndoPush;
Begin
 If GRoot=NIL Then Exit;
 GStackPush(GUndoT,GUndoS,GUndoN,GClone(GRoot),GPreIndex(GSel));
 GStackClear(GRedoT,GRedoN);
 GSnapNode:=NIL;
End;

Procedure GUndoClear;
Begin
 GStackClear(GUndoT,GUndoN);
 GStackClear(GRedoT,GRedoN);
 GSnapNode:=NIL;
End;

Procedure GMarkModified;
Begin
 GModified:=True;
End;

Procedure GRestore(Var T:Array of PGNode;Var S:Array of Integer;Var N:Integer;
                   Var OT:Array of PGNode;Var OS:Array of Integer;Var ONum:Integer);
Var
 Sel:Integer;
Begin
 If N=0 Then Exit;
 GFormBlur(PanelForm);
 MemoFree;
 If GFocus=1 Then GFocus:=0;
 GStackPush(OT,OS,ONum,GRoot,GPreIndex(GSel));
 Dec(N);
 GRoot:=T[N];
 Sel:=S[N];
 T[N]:=NIL;
 GSel:=NIL;
 GModified:=True;
 GSelect(GPreNode(Sel));
 GRedrawAll;
End;

Procedure GUndo;
Begin
 GRestore(GUndoT,GUndoS,GUndoN,GRedoT,GRedoS,GRedoN);
End;

Procedure GRedo;
Begin
 GRestore(GRedoT,GRedoS,GRedoN,GUndoT,GUndoS,GUndoN);
End;

{ --- Plan courant ------------------------------------------------------ }

Procedure GSetRoot(N:PGNode);
Begin
 GFormBlur(PanelForm);
 MemoFree;
 GFocus:=0;
 GUndoClear;
 If GRoot<>NIL Then GFree(GRoot);
 GRoot:=N;
 GSel:=NIL;
 GTreeTop:=1;
 GModified:=False;
 GSelect(GRoot);
End;

Function GT(P:PGNode;T:Integer;Const Props:String):PGNode;
Var
 N:PGNode;
Begin
 N:=GFromTpl(T);
 If Props<>''Then GSetProps(N,Props);
 If P<>NIL Then GAppend(P,N);
 GT:=N;
End;

Function GNewPlan(Const Name:String):PGNode;
Var
 R:PGNode;
Begin
 R:=GNew(nkPlan);
 GSet(R,'NAME',Name);
 GAppend(R,GNew(nkCookies));
 GNewPlan:=R;
End;

Procedure GStdListeners(R:PGNode);
Begin
 GT(R,34,'');
 GT(R,35,'');
 GT(R,36,'');
 GT(R,37,'');
End;

Function GTplPlan(K:Integer):PGNode;
Var
 R,G,H,X:PGNode;
 S:String;
Begin
 Case K of
  1:Begin
   R:=GNewPlan('Test d''une URL');
   G:=GT(R,1,'NAME=Utilisateurs|THREADS=10|RAMPUP=10|LOOPS=10');
   H:=GT(G,2,'NAME=Page d''accueil|URL=http://localhost/');
   GT(H,26,'');
   GT(G,19,'TIMERDELAY=500');
   GStdListeners(R);
  End;
  2:Begin
   R:=GNewPlan('Test d''un site Web');
   GT(R,16,'BASEURL=http://localhost|TIMEOUT=30000|CONNECTTIMEOUT=10000');
   GT(R,14,'');
   G:=GT(R,1,'NAME=Visiteurs|THREADS=20|RAMPUP=20|LOOPS=5');
   X:=GT(G,8,'NAME=Parcours du site');
   H:=GT(X,2,'NAME=Accueil|URL=/');
   GT(H,26,'');
   H:=GT(X,2,'NAME=Produits|URL=/produits');
   GT(H,26,'');
   H:=GT(X,2,'NAME=Contact|URL=/contact');
   GT(H,26,'');
   GT(G,20,'TIMERDELAY=500|TIMERRANGE=1500');
   GStdListeners(R);
   GT(R,39,'');
  End;
  3:Begin
   R:=GNewPlan('Test d''une API REST');
   GT(R,16,'BASEURL=http://localhost:8080|TIMEOUT=10000|CONNECTTIMEOUT=5000');
   X:=GT(R,14,'');
   GDelKey(X,'HEADER');
   GAddProp(X,'HEADER','Accept: application/json',False);
   GAddProp(X,'HEADER','Content-Type: application/json',False);
   X:=GT(R,17,'');
   GDelKey(X,'VAR');
   GAddProp(X,'VAR','utilisateur=demo',False);
   GAddProp(X,'VAR','motdepasse=secret',False);
   G:=GT(R,1,'NAME=Clients de l''API|THREADS=5|RAMPUP=5|LOOPS=20');
   X:=GT(G,13,'NAME=Authentification');
   S:='{"user":"${utilisateur}","password":"${motdepasse}"}';
   H:=GT(X,2,'NAME=Connexion|METHOD=POST|URL=/api/login');
   GSet(H,'BODY',S);
   GT(H,26,'');
   GT(H,32,'');
   H:=GT(G,2,'NAME=Liste des elements|URL=/api/items');
   X:=GNew(nkHeaders);
   GAddProp(X,'HEADER','Authorization: Bearer ${jeton}',False);
   GAppend(H,X);
   GT(H,26,'');
   GT(H,28,'VALUE=500');
   GT(G,19,'TIMERDELAY=200');
   GStdListeners(R);
  End;
  Else Begin
   R:=GNewPlan('Plan de test');
   GT(R,34,'');
  End;
 End;
 GTplPlan:=R;
End;

{ --- Fichiers recents et preferences --------------------------------- }

Procedure GRecentMenu;
Var
 I:Integer;
 S:String;
Begin
 MCount[mnRecent]:=GRecentN;
 For I:=1 to GRecentN do Begin
  S:=GRecent[I];
  If Length(S)>40 Then S:='...'+Copy(S,Length(S)-36,37);
  MItems^[MFirst[mnRecent]+I-1].Text:=IStr(I)+' '+S;
 End;
End;

Procedure GRecentAdd(Const Name:String);
Var
 I,J:Integer;
Begin
 If Name=''Then Exit;
 J:=0;
 For I:=1 to GRecentN do If UpStr(GRecent[I])=UpStr(Name)Then J:=I;
 If J=0 Then Begin
  If GRecentN<MaxRecent Then Inc(GRecentN);
  J:=GRecentN;
 End;
 For I:=J downto 2 do GRecent[I]:=GRecent[I-1];
 GRecent[1]:=Name;
 GRecentMenu;
End;

Function GIniPath:String;
Var
 S:String;
Begin
 {$IFDEF WINDOWS}
 S:=GetEnv('APPDATA');
 If S<>''Then Begin
  GIniPath:=S+'\PMETER.INI';
  Exit;
 End;
 {$ENDIF}
 {$IFDEF UNIX}
 S:=GetEnv('HOME');
 If S<>''Then Begin
  GIniPath:=S+'/.pmeter.ini';
  Exit;
 End;
 {$ENDIF}
 S:=GDirOf(ParamStr(0));
 GIniPath:=S+'PMETER.INI';
End;

Procedure GLoadPrefs;
Var
 F:Text;
 L,K,V:String;
Begin
 OptToolbar:=True;
 OptOpenHtml:=False;
 OptKeepBody:=True;
 OptConfirm:=True;
 OptMaxCap:=MaxCap;
 GSplit:=0;
 GRecentN:=0;
 Assign(F,GIniPath);
 {$I-}Reset(F);{$I+}
 If IOResult=0 Then Begin
  While Not EOF(F)do Begin
   ReadLn(F,L);
   If SplitAt(L,'=',K,V)Then Begin
    K:=UpStr(Trim(K));
    V:=Trim(V);
    If K='TOOLBAR'Then OptToolbar:=StrToBool(V,True) Else
    If K='OPENHTML'Then OptOpenHtml:=StrToBool(V,False) Else
    If K='KEEPBODY'Then OptKeepBody:=StrToBool(V,True) Else
    If K='CONFIRM'Then OptConfirm:=StrToBool(V,True) Else
    If K='MAXCAP'Then OptMaxCap:=StrToLong(V,MaxCap) Else
    If K='SPLIT'Then GSplit:=StrToLong(V,0) Else
    If(K='RECENT')and(GRecentN<MaxRecent)and(V<>'')Then Begin
     Inc(GRecentN);
     GRecent[GRecentN]:=V;
    End;
   End;
  End;
  Close(F);
 End;
 If(OptMaxCap<1)or(OptMaxCap>MaxCap)Then OptMaxCap:=MaxCap;
End;

Procedure GSavePrefs;
Var
 F:Text;
 I:Integer;
Begin
 Assign(F,GIniPath);
 {$I-}Rewrite(F);{$I+}
 If IOResult<>0 Then Exit;
 WriteLn(F,'[PMETER]');
 WriteLn(F,'TOOLBAR=',BoolStr(OptToolbar));
 WriteLn(F,'OPENHTML=',BoolStr(OptOpenHtml));
 WriteLn(F,'KEEPBODY=',BoolStr(OptKeepBody));
 WriteLn(F,'CONFIRM=',BoolStr(OptConfirm));
 WriteLn(F,'MAXCAP=',OptMaxCap);
 WriteLn(F,'SPLIT=',GSplit);
 For I:=1 to GRecentN do WriteLn(F,'RECENT=',GRecent[I]);
 {$I-}Close(F);{$I+}
 If IOResult<>0 Then;
End;

{ --- Compilation de l'arbre en plan executable ----------------------- }

Function GCompile(Root:PGNode;ShowAll:Boolean):Boolean;
Var
 Tmp:String;
 Ok:Boolean;
 Err:Integer;
Begin
 Tmp:=GTempDir+'pmgui.pmt';
 GCompile:=False;
 If Not GWriteFile(Tmp,Root)Then Begin
  GError('Impossible d''e~crire le fichier temporaire '+Tmp);
  Exit;
 End;
 GCapBegin;
 ClearPlan;
 Ok:=LoadPlanPMT(Tmp);
 Err:=0;
 If Ok Then Begin
  ApplyVarOverrides;
  Err:=ValidatePlan;
  If GFileName<>''Then PlanFile:=GFileName;
  If ShowAll Then Begin
   WriteLn;
   PrintPlan;
   WriteLn;
   If Err=0 Then WriteLn('Le plan ne contient aucune erreur.')
            Else WriteLn(Err,' erreur(s) dans le plan.');
  End;
 End;
 GCapEnd;
 If Not Ok or(Err>0)Then Begin
  GCapShow('Erreurs dans le plan de test');
  Exit;
 End;
 If ShowAll Then GCapShow('Ve~rification du plan de test');
 GCompile:=True;
End;

{ --- Ouverture et enregistrement ------------------------------------- }

Function GSaveTo(Const Name:String):Boolean;
Begin
 GSaveTo:=False;
 If GExtOf(Name)='JMX'Then Begin
  If Not GCompile(GRoot,False)Then Exit;
  If Not ExportJMX(Name)Then Begin
   GError('Impossible d''exporter le plan vers '+Name);
   Exit;
  End;
  GSetStatus(Fr('Plan exporte~ au format JMeter : ')+Name);
  GSaveTo:=True;
  Exit;
 End;
 If Not GWriteFile(Name,GRoot)Then Begin
  GError('Impossible d''enregistrer le fichier '+Name);
  Exit;
 End;
 GFileName:=Name;
 GModified:=False;
 GRecentAdd(Name);
 GSetStatus(Fr('Plan enregistre~ : ')+Name);
 GStatus:='';
 GSaveTo:=True;
End;

Function GSave(AsNew:Boolean):Boolean;
Var
 S:String;
Begin
 GSave:=False;
 S:=GFileName;
 If AsNew or(S='')Then Begin
  If S=''Then S:='plan.pmt';
  If Not GFileDialog('Enregistrer le plan de test','PMT;JMX',True,S)Then Exit;
 End;
 GSave:=GSaveTo(S);
 GDrawStatus;
End;

Function GConfirmSave:Boolean;
Begin
 GConfirmSave:=True;
 If Not GModified Then Exit;
 Case GMsgBox('Plan modifie~','Le plan de test a e~te~ modifie~.|Voulez-vous enregistrer les modifications ?',
              mbYesNoCancel)of
  cmYes:GConfirmSave:=GSave(False);
  cmNo:;
  Else GConfirmSave:=False;
 End;
End;

Function GLoadTree(Const Name:String):PGNode;
Var
 Tmp:String;
 Ok:Boolean;
Begin
 GLoadTree:=NIL;
 If Not GFileExists(Name)Then Begin
  GError('Fichier introuvable :|'+Name);
  Exit;
 End;
 If GExtOf(Name)='JMX'Then Begin
  Tmp:=GTempDir+'pmimport.pmt';
  GCapBegin;
  ClearPlan;
  Ok:=LoadPlan(Name);
  If Ok Then Ok:=SavePlanPMT(Tmp);
  GCapEnd;
  If Not Ok Then Begin
   GCapShow('Importation du fichier JMeter');
   Exit;
  End;
  GLoadTree:=GReadFile(Tmp);
 End
  Else
 Begin
  GLoadTree:=GReadFile(Name);
 End;
End;

Procedure GOpenFile(Const Name:String);
Var
 N:PGNode;
 S:String;
Begin
 N:=GLoadTree(Name);
 If N=NIL Then Begin
  GRedrawAll;
  Exit;
 End;
 GSetRoot(N);
 GRecentAdd(Name);
 If GExtOf(Name)='JMX'Then Begin
  S:=Copy(Name,1,Length(Name)-3)+'pmt';
  GFileName:=S;
  GModified:=True;
  GStatus:=Fr('Plan JMeter importe~ : ')+Name;
 End
  Else
 Begin
  GFileName:=Name;
  GStatus:='';
 End;
 GRedrawAll;
 GStatus:='';
End;

Procedure GOpen;
Var
 S:String;
Begin
 If Not GConfirmSave Then Exit;
 S:=GFileName;
 If GFileDialog('Ouvrir un plan de test','PMT;JMX',False,S)Then GOpenFile(S)
                                                         Else GRedrawAll;
End;

Procedure GMerge;
Var
 S:String;
 N,C,D:PGNode;
 Cnt:Integer;
Begin
 S:='';
 If Not GFileDialog('Fusionner un plan de test','PMT;JMX',False,S)Then Exit;
 N:=GLoadTree(S);
 If N=NIL Then Exit;
 GUndoPush;
 Cnt:=0;
 C:=N^.First;
 While C<>NIL do Begin
  D:=C^.Next;
  If GCanContain(GRoot,C^.Kind,NIL)Then Begin
   GUnlink(C);
   GAppend(GRoot,C);
   Inc(Cnt);
  End;
  C:=D;
 End;
 GFree(N);
 GMarkModified;
 GSelect(GSel);
 GRedrawAll;
 GInfo(IStr(Cnt)+Fr(' e~le~ment(s) ajoute~(s) au plan.'));
End;

{ --- Arbre : ajout, presse-papiers, deplacements --------------------- }

 { Parent qui recevra un nouvel element de type K a partir de la
   selection : la selection elle-meme, son parent ou un ancetre }
Function GAddParent(K:Byte):PGNode;
Var
 P:PGNode;
Begin
 GAddParent:=NIL;
 P:=GSel;
 While P<>NIL do Begin
  If GCanContain(P,K,NIL)Then Begin
   GAddParent:=P;
   Exit;
  End;
  P:=P^.Parent;
 End;
End;

Procedure GInsertNode(N:PGNode);
Var
 P:PGNode;
Begin
 P:=GAddParent(N^.Kind);
 If P=NIL Then Begin
  GFree(N);
  GError('Cet e~le~ment ne peut pas e^tre ajoute~ a` cet endroit.');
  Exit;
 End;
 GUndoPush;
 If(GSel<>P)and(GSel^.Parent=P)Then GInsertAfter(GSel,N)
                                Else GAppend(P,N);
 P^.Open:=True;
 GMarkModified;
 GSelect(N);
 GRedrawAll;
End;

Procedure GAddTpl(T:Integer);
Begin
 GInsertNode(GFromTpl(T));
End;

Procedure GWrapTpl(T:Integer);
Var
 C,S:PGNode;
Begin
 S:=GSel;
 If(S=NIL)or Not GIsStep(S^.Kind)or Not GCanContain(S^.Parent,TplKind[T],NIL)Then Exit;
 GUndoPush;
 C:=GFromTpl(T);
 GInsertAfter(S,C);
 GUnlink(S);
 GAppend(C,S);
 C^.Open:=True;
 GMarkModified;
 GSelect(C);
 GRedrawAll;
End;

 { Representation texte d'un sous-arbre (presse-papiers du systeme) }
Procedure GNodeText(N:PGNode;D:Integer;Var L:PItem);
Var
 P:PItem;
 C:PGNode;
 S:String;
Begin
 S:='';
 While Length(S)<D*2 do S:=S+' ';
 If N^.Off Then AddItem(L,0,S+'['+GKindName(N^.Kind)+'] '+GLabel(N)+' (desactive)','','','',0)
           Else AddItem(L,0,S+'['+GKindName(N^.Kind)+'] '+GLabel(N),'','','',0);
 P:=N^.Props;
 While P<>NIL do Begin
  If P^.Off Then AddItem(L,0,S+'  -'+PS(P^.A)+'='+PS(P^.B),'','','',0)
            Else AddItem(L,0,S+'  '+PS(P^.A)+'='+PS(P^.B),'','','',0);
  P:=P^.Next;
 End;
 C:=N^.First;
 While C<>NIL do Begin
  GNodeText(C,D+1,L);
  C:=C^.Next;
 End;
End;

Procedure GCopyNode;
Var
 L:PItem;
Begin
 If GSel=NIL Then Exit;
 If GClipNode<>NIL Then GFree(GClipNode);
 GClipNode:=GClone(GSel);
 L:=NIL;
 GNodeText(GSel,0,L);
 ClipSetLines(L);
 FreeItems(L);
 GSetStatus(Fr('Copie~ : ')+Fr(GLabel(GSel)));
 GStatus:='';
End;

Procedure GDeleteNode(Ask:Boolean);
Var
 N,S:PGNode;
Begin
 N:=GSel;
 If(N=NIL)or(N=GRoot)Then Exit;
 If Ask and OptConfirm Then
  If GMsgBox('Supprimer','Supprimer l''e~le~ment "'+GLabel(N)+'"'+Copy(' et ses enfants',1,
             16*Ord(N^.First<>NIL))+' ?',mbYesNo)<>cmYes Then Exit;
 GUndoPush;
 GFormBlur(PanelForm);
 MemoFree;
 If GFocus=1 Then GFocus:=0;
 S:=N^.Next;
 If S=NIL Then S:=GPrev(N);
 If S=NIL Then S:=N^.Parent;
 GUnlink(N);
 GFree(N);
 GSel:=NIL;
 GMarkModified;
 GSelect(S);
 GRedrawAll;
End;

Procedure GCutNode;
Begin
 If(GSel=NIL)or(GSel=GRoot)Then Exit;
 GCopyNode;
 GDeleteNode(False);
End;

Function GPasteParent:PGNode;
Begin
 If GClipNode=NIL Then GPasteParent:=NIL
                  Else GPasteParent:=GAddParent(GClipNode^.Kind);
End;

Procedure GPasteNode;
Begin
 If GClipNode=NIL Then Exit;
 GInsertNode(GClone(GClipNode));
End;

Procedure GDupNode;
Var
 N:PGNode;
Begin
 If(GSel=NIL)or(GSel=GRoot)Then Exit;
 If Not GCanContain(GSel^.Parent,GSel^.Kind,NIL)Then Exit;
 GUndoPush;
 N:=GClone(GSel);
 GInsertAfter(GSel,N);
 GMarkModified;
 GSelect(N);
 GRedrawAll;
End;

Function GHasName(N:PGNode):Boolean;
Begin
 GHasName:=(N<>NIL)and((N^.Kind in[nkPlan,nkGroup,nkListener])or GIsStep(N^.Kind));
End;

Procedure GRename;
Var
 S:String;
Begin
 If Not GHasName(GSel)Then Exit;
 S:=GGet(GSel,'NAME');
 If GInputBox('Renommer','Nouveau nom',S)and(S<>GGet(GSel,'NAME'))Then Begin
  GUndoPush;
  GSet(GSel,'NAME',S);
  GMarkModified;
  GSelect(GSel);
 End;
 GRedrawAll;
End;

Procedure GToggle;
Begin
 If(GSel=NIL)or(GSel=GRoot)Then Exit;
 GUndoPush;
 GSel^.Off:=Not GSel^.Off;
 GMarkModified;
 GuBegin;
 GDrawTree;
 GDrawPanel;
 GDrawStatus;
 GuEnd;
End;

Procedure GMoveNode(Dir:Integer);
Var
 N,P:PGNode;
Begin
 N:=GSel;
 If(N=NIL)or(N=GRoot)Then Exit;
 If Dir<0 Then Begin
  P:=GPrev(N);
  If P=NIL Then Exit;
  GUndoPush;
  GUnlink(N);
  GInsertBefore(P,N);
 End
  Else
 Begin
  P:=N^.Next;
  If P=NIL Then Exit;
  GUndoPush;
  GUnlink(N);
  GInsertAfter(P,N);
 End;
 GMarkModified;
 GSelect(N);
 GDrawStatus;
End;

 { Deplacement par glisser-deposer : vers l'interieur de T ou apres T }
Function GDropOk(N,T:PGNode;Var Inside:Boolean):Boolean;
Begin
 GDropOk:=False;
 Inside:=False;
 If(N=NIL)or(T=NIL)or(N=T)or(N=GRoot)or GIsAncestor(N,T)Then Exit;
 If GCanContain(T,N^.Kind,N)Then Begin
  Inside:=True;
  GDropOk:=True;
 End
  Else
 If(T^.Parent<>NIL)and GCanContain(T^.Parent,N^.Kind,N)Then GDropOk:=True;
End;

Procedure GDropNode(N,T:PGNode);
Var
 Inside:Boolean;
Begin
 If Not GDropOk(N,T,Inside)Then Exit;
 GUndoPush;
 GUnlink(N);
 If Inside Then Begin
  GAppend(T,N);
  T^.Open:=True;
 End
  Else
 GInsertAfter(T,N);
 GMarkModified;
 GSelect(N);
 GRedrawAll;
End;

Procedure GExpandAll(Open:Boolean);

 Procedure Walk(P:PGNode);
 Var
  C:PGNode;
 Begin
  P^.Open:=Open or(P=GRoot);
  C:=P^.First;
  While C<>NIL do Begin
   Walk(C);
   C:=C^.Next;
  End;
 End;

Begin
 If GRoot=NIL Then Exit;
 Walk(GRoot);
 If Not Open Then GSel:=GRoot;
 GSelect(GSel);
 GDrawTree;
End;

{ --- Recherche et remplacement --------------------------------------- }

Function GMatch(Const S:String):Boolean;
Begin
 If GFindCase Then GMatch:=Pos(GFindText,S)>0
              Else GMatch:=Pos(UpStr(GFindText),UpStr(S))>0;
End;

Function GNodeMatch(N:PGNode):Boolean;
Var
 P:PItem;
Begin
 GNodeMatch:=True;
 If GMatch(GLabel(N))Then Exit;
 P:=N^.Props;
 While P<>NIL do Begin
  If GMatch(PS(P^.B))Then Exit;
  P:=P^.Next;
 End;
 GNodeMatch:=False;
End;

Function GMarkAll:Integer;
Var
 C:Integer;

 Procedure Walk(P:PGNode);
 Var
  Q:PGNode;
 Begin
  P^.Mark:=(GFindText<>'')and GNodeMatch(P);
  If P^.Mark Then Begin
   Inc(C);
   Q:=P^.Parent;
   While Q<>NIL do Begin
    Q^.Open:=True;
    Q:=Q^.Parent;
   End;
  End;
  Q:=P^.First;
  While Q<>NIL do Begin
   Walk(Q);
   Q:=Q^.Next;
  End;
 End;

Begin
 C:=0;
 If GRoot<>NIL Then Walk(GRoot);
 GMarkAll:=C;
End;

Function GNodeCount(N:PGNode):Integer;
Var
 C:PGNode;
 R:Integer;
Begin
 R:=1;
 C:=N^.First;
 While C<>NIL do Begin
  Inc(R,GNodeCount(C));
  C:=C^.Next;
 End;
 GNodeCount:=R;
End;

Procedure GFindNext;
Var
 I,K,Total_:Integer;
 N:PGNode;
Begin
 If GFindText=''Then Exit;
 K:=GPreIndex(GSel);
 Total_:=GNodeCount(GRoot);
 For I:=1 to Total_ do Begin
  N:=GPreNode((K+I-1)mod Total_+1);
  If N^.Mark Then Begin
   GSelect(N);
   GSetStatus(Fr('Trouve~ : ')+Fr(GLabel(N)));
   GStatus:='';
   Exit;
  End;
 End;
 GSetStatus(Fr('Aucun e~le~ment ne contient "')+GFindText+'"');
 GStatus:='';
End;

Procedure GFind;
Var
 N:Integer;
Begin
 DlgBegin;
 DlgSet('FIND',GFindText);
 DlgSet('CASE',BoolStr(GFindCase));
 GAddField(DlgForm,fkText,'Texte a` rechercher','FIND','');
 GAddField(DlgForm,fkCheck,'Respecter la casse','CASE','0');
 GAddField(DlgForm,fkNote,'','','La recherche porte sur les noms et sur toutes les proprie~te~s des e~le~ments. '+
           'Les e~le~ments trouve~s sont surligne~s ; F3 passe au suivant.');
 DlgButtons('Rechercher');
 If GDlgForm('Rechercher',480)<>cmOk Then Exit;
 GFindText:=DlgVal('FIND');
 GFindCase:=DlgBool('CASE');
 N:=GMarkAll;
 GBuildVis;
 GRedrawAll;
 If N=0 Then GInfo('Aucun e~le~ment ne contient "'+GFindText+'".')
        Else GFindNext;
End;

Function ReplaceCI(S:String;Const Old,New:String;CaseS:Boolean;Var Cnt:Integer):String;
Var
 R,U,UO:String;
 P:Integer;
Begin
 R:='';
 If Old=''Then Begin
  ReplaceCI:=S;
  Exit;
 End;
 If CaseS Then UO:=Old
          Else UO:=UpStr(Old);
 Repeat
  If CaseS Then U:=S
           Else U:=UpStr(S);
  P:=Pos(UO,U);
  If P>0 Then Begin
   R:=R+Copy(S,1,P-1)+New;
   Delete(S,1,P+Length(Old)-1);
   Inc(Cnt);
  End;
 Until(P=0)or(Length(R)>=255);
 ReplaceCI:=Copy(R+S,1,255);
End;

Procedure GReplace;
Var
 Old,New:String;
 Cnt:Integer;
 CaseS:Boolean;

 Procedure Walk(N:PGNode);
 Var
  P:PItem;
  C:PGNode;
  Before:Integer;
  S:String;
 Begin
  P:=N^.Props;
  While P<>NIL do Begin
   Before:=Cnt;
   S:=ReplaceCI(PS(P^.B),Old,New,CaseS,Cnt);
   If Cnt<>Before Then SetPStr(P^.B,S);
   P:=P^.Next;
  End;
  C:=N^.First;
  While C<>NIL do Begin
   Walk(C);
   C:=C^.Next;
  End;
 End;

Begin
 DlgBegin;
 DlgSet('FIND',GFindText);
 DlgSet('CASE',BoolStr(GFindCase));
 GAddField(DlgForm,fkText,'Rechercher','FIND','');
 GAddField(DlgForm,fkText,'Remplacer par','REPL','');
 GAddField(DlgForm,fkCheck,'Respecter la casse','CASE','0');
 GAddField(DlgForm,fkNote,'','','Le remplacement s''applique aux valeurs de toutes les proprie~te~s du plan '+
           '(noms, URL, en-te^tes, variables...). Il peut e^tre annule~ avec Ctrl+Z.');
 DlgButtons('Remplacer tout');
 If GDlgForm('Remplacer',480)<>cmOk Then Exit;
 Old:=DlgVal('FIND');
 New:=DlgVal('REPL');
 CaseS:=DlgBool('CASE');
 GFindText:=Old;
 GFindCase:=CaseS;
 If Old=''Then Exit;
 GUndoPush;
 Cnt:=0;
 Walk(GRoot);
 If Cnt>0 Then GMarkModified;
 GSelect(GSel);
 GRedrawAll;
 GInfo(IStr(Cnt)+Fr(' remplacement(s) effectue~(s).'));
End;

Procedure GClearFind;
Begin
 GFindText:='';
 GMarkAll;
 GDrawTree;
End;

{ --- Boites de dialogue de l'application ----------------------------- }

Procedure GPrefsDlg;
Begin
 DlgBegin;
 DlgSet('TOOLBAR',BoolStr(OptToolbar));
 DlgSet('OPENHTML',BoolStr(OptOpenHtml));
 DlgSet('KEEPBODY',BoolStr(OptKeepBody));
 DlgSet('CONFIRM',BoolStr(OptConfirm));
 DlgSet('MAXCAP',IStr(OptMaxCap));
 DlgSet('SUMMARY',IStr(SummaryInterval));
 GAddField(DlgForm,fkCheck,'Afficher la barre d''outils','TOOLBAR','1');
 GAddField(DlgForm,fkCheck,'Ouvrir le tableau de bord HTML apre`s chaque test','OPENHTML','0');
 GAddField(DlgForm,fkCheck,'Conserver le corps des re~ponses (arbre de re~sultats)','KEEPBODY','1');
 GAddField(DlgForm,fkCheck,'Confirmer les suppressions','CONFIRM','1');
 GAddField(DlgForm,fkNum,'E~chantillons conserve~s (arbre)','MAXCAP','');
 GAddField(DlgForm,fkNum,'Re~sume~ pe~riodique dans le journal (s)','SUMMARY','');
 GAddField(DlgForm,fkNote,'','','Les pre~fe~rences sont enregistre~es dans '+GIniPath+'.');
 DlgButtons('OK');
 If GDlgForm('Pre~fe~rences',600)<>cmOk Then Exit;
 OptToolbar:=DlgBool('TOOLBAR');
 OptOpenHtml:=DlgBool('OPENHTML');
 OptKeepBody:=DlgBool('KEEPBODY');
 OptConfirm:=DlgBool('CONFIRM');
 OptMaxCap:=StrToLong(DlgVal('MAXCAP'),MaxCap);
 If(OptMaxCap<1)or(OptMaxCap>MaxCap)Then OptMaxCap:=MaxCap;
 SummaryInterval:=StrToLong(DlgVal('SUMMARY'),SummaryInterval);
 GSavePrefs;
 GRedrawAll;
End;

Procedure GOverridesDlg;
Begin
 DlgBegin;
 DlgSet('THREADS',IStr(GSaveOvThreads));
 DlgSet('LOOPS',IStr(GSaveOvLoops));
 If GSaveOvRampUp>=0 Then DlgSet('RAMPUP',IStr(GSaveOvRampUp));
 DlgSet('DURATION',IStr(GSaveOvDuration));
 DlgSet('NOTIMERS',BoolStr(GUserNoTimers));
 GAddField(DlgForm,fkNum,'Unite~s par groupe (0 = plan)','THREADS','');
 GAddField(DlgForm,fkText,'Ite~rations (0 = plan, -1 = infini)','LOOPS','');
 GAddField(DlgForm,fkText,'Monte~e en charge (s, vide = plan)','RAMPUP','');
 GAddField(DlgForm,fkNum,'Dure~e (s, 0 = plan)','DURATION','');
 GAddField(DlgForm,fkCheck,'Ignorer les minuteries et les pauses','NOTIMERS','0');
 GAddField(DlgForm,fkNote,'','','Ces valeurs remplacent celles des groupes d''unite~s pour toutes les '+
           'exe~cutions de cette session, sans modifier le plan.');
 DlgButtons('OK');
 If GDlgForm('Parame`tres d''exe~cution',600)<>cmOk Then Exit;
 GSaveOvThreads:=StrToLong(DlgVal('THREADS'),0);
 GSaveOvLoops:=StrToLong(DlgVal('LOOPS'),0);
 If Trim(DlgVal('RAMPUP'))=''Then GSaveOvRampUp:=-1
                             Else GSaveOvRampUp:=StrToLong(DlgVal('RAMPUP'),-1);
 GSaveOvDuration:=StrToLong(DlgVal('DURATION'),0);
 GUserNoTimers:=DlgBool('NOTIMERS');
End;

Procedure GFunctionsDlg;
Var
 S,V:String;
 I,J:Integer;
 R:Word;
Begin
 DlgBegin;
 S:='';
 For I:=1 to MaxFuncs do If I<>11 Then Begin
  If S<>''Then S:=S+'|';
  S:=S+FuncText[I];
 End;
 DlgSet('FUNC',FuncText[1]);
 GAddField(DlgForm,fkCombo,'Fonction','FUNC',S);
 GAddField(DlgForm,fkNote,'','',
  'Les fonctions et variables ${...} sont remplace~es a` l''exe~cution dans les URL, les corps, '+
  'les en-te^tes, les conditions et les noms. Inse~rer place la fonction dans le dernier champ '+
  'actif du panneau ; Copier la place dans le presse-papiers.');
 S:='';
 For I:=1 to MaxFuncs do If I<>11 Then S:=S+FuncText[I]+' : '+FuncDesc[I]+'|';
 GAddField(DlgForm,fkNote,'','',Copy(S,1,255));
 GAddField(DlgForm,fkButton,'Inse~rer','',IStr(cmOk));
 GAddField(DlgForm,fkButton,'Copier','',IStr(cmCopy));
 GAddField(DlgForm,fkButton,'Fermer','',IStr(cmCancel));
 R:=GDlgForm('Assistant de fonctions',600);
 V:=DlgVal('FUNC');
 I:=1;
 For J:=1 to MaxFuncs do If FuncText[J]=V Then I:=J;
 If R=cmCopy Then Begin
  ClipSetStr(FuncText[I]);
  GSetStatus(Fr('Copie~ dans le presse-papiers : ')+FuncText[I]);
  GStatus:='';
 End
  Else
 If R=cmOk Then Begin
  If(PanelForm^.Focus>0)and GFieldInsert(FuncText[I])Then
  Else Begin
   ClipSetStr(FuncText[I]);
   GInfo('Aucun champ actif : la fonction '+FuncText[I]+' a e~te~ copie~e dans le presse-papiers.');
  End;
 End;
End;

Procedure GWizard;
Var
 R,G,H:PGNode;
 U,Host,Path:String;
 Tls:Boolean;
 Port:Word;
Begin
 DlgBegin;
 DlgSet('URL','http://localhost/');
 DlgSet('METHOD','GET');
 DlgSet('THREADS','10');
 DlgSet('RAMPUP','10');
 DlgSet('LOOPS','10');
 DlgSet('DURATION','0');
 DlgSet('THINK','500');
 DlgSet('CODE','true');
 DlgSet('LST','true');
 GAddField(DlgForm,fkText,'URL a` tester','URL','');
 GAddField(DlgForm,fkCombo,'Me~thode','METHOD','GET|POST|PUT|DELETE|HEAD');
 GAddField(DlgForm,fkText,'Corps (POST/PUT)','BODY','');
 GAddField(DlgForm,fkNum,'Utilisateurs simultane~s','THREADS','');
 GAddField(DlgForm,fkNum,'Monte~e en charge (s)','RAMPUP','');
 GAddField(DlgForm,fkText,'Ite~rations par utilisateur','LOOPS','');
 GAddField(DlgForm,fkNum,'Dure~e maximale (s, 0 = aucune)','DURATION','');
 GAddField(DlgForm,fkNum,'Pause entre les reque^tes (ms)','THINK','');
 GAddField(DlgForm,fkCheck,'Ve~rifier le code de re~ponse 2xx','CODE','1');
 GAddField(DlgForm,fkCheck,'Ajouter les re~cepteurs (rapports, arbre, graphique)','LST','1');
 DlgButtons('Cre~er le plan');
 If GDlgForm('Assistant de test d''URL',620)<>cmOk Then Exit;
 U:=Trim(DlgVal('URL'));
 If Pos('://',U)=0 Then U:='http://'+U;
 If Not ParseUrl(U,Tls,Host,Port,Path)Then Begin
  GError('URL invalide : '+U);
  Exit;
 End;
 If Not GConfirmSave Then Exit;
 R:=GNewPlan('Test de '+Host);
 G:=GT(R,1,'');
 GSet(G,'NAME','Utilisateurs');
 GSet(G,'THREADS',DlgVal('THREADS'));
 GSet(G,'RAMPUP',DlgVal('RAMPUP'));
 GSet(G,'LOOPS',DlgVal('LOOPS'));
 If StrToLong(DlgVal('DURATION'),0)>0 Then GSet(G,'DURATION',DlgVal('DURATION'));
 H:=GT(G,2,'');
 GSet(H,'NAME',DlgVal('METHOD')+' '+Path);
 GSet(H,'METHOD',DlgVal('METHOD'));
 GSet(H,'URL',U);
 If DlgVal('BODY')<>''Then GSet(H,'BODY',DlgVal('BODY'));
 If DlgBool('CODE')Then GT(H,26,'VALUE=2xx');
 If StrToLong(DlgVal('THINK'),0)>0 Then GT(G,19,'TIMERDELAY='+IStr(StrToLong(DlgVal('THINK'),0)));
 If DlgBool('LST')Then GStdListeners(R);
 GSetRoot(R);
 GFileName:='';
 GModified:=True;
 GSelect(H);
 GRedrawAll;
End;

Procedure GAbout;
Begin
 GMsgBox('A` propos de PMETER',
  'PMETER '+PMeterVersion+' - Tests de charge et de performance|'+
  'Clone de JMeter e~crit en Pascal (interface : unite~ Graph)||'+
  'Gladir.com - www.gladir.com/dev-cools||'+
  'Re~sultats : '+IStr(Total.Count)+Fr(' e~chantillon(s)'),mbOk);
End;

Procedure GWriteKeys;
Begin
 WriteLn('RACCOURCIS CLAVIER DE L''INTERFACE GRAPHIQUE');
 WriteLn;
 WriteLn('Fichier          Ctrl+N nouveau, Ctrl+O ouvrir, Ctrl+S enregistrer, Ctrl+Q quitter');
 WriteLn('Edition          Ctrl+Z annuler, Ctrl+Y retablir');
 WriteLn('                 Ctrl+X couper, Ctrl+C copier, Ctrl+V coller, Ctrl+D dupliquer');
 WriteLn('                 Suppr supprimer, F2 renommer, Ctrl+T activer/desactiver');
 WriteLn('                 Inser ajouter un element, Ctrl+Haut/Bas deplacer l''element');
 WriteLn('Recherche        Ctrl+F rechercher, F3 suivant, Ctrl+H remplacer (dans l''arbre)');
 WriteLn('Execution        Ctrl+R demarrer, F6 sans pauses, F7 valider, Echap arreter');
 WriteLn('                 (deux fois : arret immediat), Ctrl+E effacer les resultats');
 WriteLn('Resultats        Ctrl+G graphiques plein ecran, Ctrl+L journal, Ctrl+P plan (texte)');
 WriteLn('Menus            F10 ou F12 barre de menus, Maj+F10 ou F11 menu contextuel');
 WriteLn('                 Alt+F/E/R/X/S/O/T/A (DOS) ouvre directement un menu');
 WriteLn('Arbre            Haut/Bas/Pg.Prec/Pg.Suiv/Debut/Fin : selection');
 WriteLn('                 Gauche/Droite ou -/+ : replier/deplier, * : tout deplier');
 WriteLn('                 Entree ou Tab : passer au panneau des proprietes');
 WriteLn('                 Glisser-deposer a la souris pour deplacer un element');
 WriteLn('                 Clic droit : menu contextuel (ajouter, couper, copier, coller...)');
 WriteLn('Proprietes       Tab/Maj+Tab champ suivant/precedent, Echap retour a l''arbre');
 WriteLn('                 F4 ou Espace : ouvrir une liste ou choisir un fichier');
 WriteLn('                 Ctrl+A tout selectionner, Maj+fleches selectionner');
 WriteLn('                 Clic droit : couper, copier, coller, inserer une fonction ${...}');
 WriteLn('Recepteurs       Haut/Bas : ligne, Gauche/Droite : onglet (arbre de resultats)');
 WriteLn('Autres           F1 aide, F5 redessiner l''ecran');
End;

Procedure GHelp(Kind:Integer);
Begin
 GCapBegin;
 Case Kind of
  1:GWriteKeys;
  2:ShowHelp;
  Else Begin
   WriteLn('PMETER - INTERFACE GRAPHIQUE');
   WriteLn;
   WriteLn('La fenetre principale presente a gauche l''arbre du plan de test et a droite');
   WriteLn('les proprietes de l''element selectionne. Comme dans JMeter, le plan contient');
   WriteLn('des groupes d''unites (utilisateurs virtuels) qui executent des echantillonneurs');
   WriteLn('(requetes HTTP, TCP, DNS, fichiers, programmes, pauses) organises par des');
   WriteLn('controleurs logiques (transaction, boucle, Si, Tant que, une seule fois).');
   WriteLn;
   WriteLn('Ajout d''elements : menu Edition > Ajouter, touche Inser, bouton + de la barre');
   WriteLn('d''outils ou clic droit sur l''arbre. Seuls les elements autorises a l''endroit');
   WriteLn('selectionne sont actifs (par exemple, une assertion dans une requete).');
   WriteLn('Inserer comme parent place l''element selectionne dans un nouveau controleur.');
   WriteLn;
   WriteLn('Copier/coller : les elements copies (avec leurs enfants) peuvent etre colles');
   WriteLn('dans un autre groupe ou un autre plan ouvert ensuite. Leur description texte');
   WriteLn('est aussi placee dans le presse-papiers du systeme. Dans les champs de saisie,');
   WriteLn('Ctrl+X, Ctrl+C et Ctrl+V agissent sur le texte.');
   WriteLn;
   WriteLn('Execution : Ctrl+R demarre le test. Les recepteurs (rapport de synthese,');
   WriteLn('rapport agrege, arbre de resultats, graphique) se mettent a jour pendant le test.');
   WriteLn('Echap arrete le test ; une seconde pression l''interrompt immediatement.');
   WriteLn('Le journal d''execution (Ctrl+L) contient les messages du moteur.');
   WriteLn;
   WriteLn('Fichiers : les plans sont enregistres au format texte PMT. Les plans JMeter');
   WriteLn('(.jmx) peuvent etre ouverts, fusionnes ou exportes.');
   WriteLn;
   GWriteKeys;
   WriteLn;
   ShowHelp;
  End;
 End;
 GCapEnd;
 Case Kind of
  1:GCapShow('Raccourcis clavier');
  2:GCapShow('Options de la ligne de commande');
  Else GCapShow('Aide de PMETER');
 End;
End;

{ --- Execution du test ------------------------------------------------- }

Function GGroupOf(N:PGNode):PGNode;
Begin
 While(N<>NIL)and(N^.Kind<>nkGroup)do N:=N^.Parent;
 GGroupOf:=N;
End;

Function GTreeHas(K:Byte;Const Typ:String):Boolean;
Var
 C:PGNode;
Begin
 GTreeHas:=False;
 C:=GRoot^.First;
 While C<>NIL do Begin
  If(C^.Kind=K)and Not C^.Off and((Typ='')or(UpStr(GGet(C,'TYPE'))=Typ))Then GTreeHas:=True;
  C:=C^.Next;
 End;
End;

 { Mode : 0 normal, 1 sans pauses, 2 validation, 3 groupe selectionne }
Procedure GRun(Mode:Integer);
Var
 Root,G,C,Sg:PGNode;
 Ok:Boolean;
 H:String;
 I:Integer;
Begin
 If GRunning Then Exit;
 GFormBlur(PanelForm);
 If GFocus=1 Then GFocus:=0;
 Root:=GRoot;
 If Mode=3 Then Begin
  Sg:=GGroupOf(GSel);
  If Sg=NIL Then Exit;
  I:=0;
  C:=GRoot^.First;
  While(C<>NIL)and(C<>Sg)do Begin
   Inc(I);
   C:=C^.Next;
  End;
  Root:=GClone(GRoot);
  G:=Root^.First;
  While G<>NIL do Begin
   If(G^.Kind=nkGroup)Then Begin
    If I<>0 Then G^.Off:=True
            Else G^.Off:=False;
   End;
   Dec(I);
   G:=G^.Next;
  End;
 End;
 Ok:=GCompile(Root,False);
 If Root<>GRoot Then GFree(Root);
 If Not Ok Then Begin
  GRedrawAll;
  Exit;
 End;
 OvThreads:=GSaveOvThreads;
 OvLoops:=GSaveOvLoops;
 OvRampUp:=GSaveOvRampUp;
 OvDuration:=GSaveOvDuration;
 IgnoreTimers:=GUserNoTimers or(Mode in[1,2]);
 If Mode=2 Then Begin
  OvThreads:=1;
  OvLoops:=1;
  OvRampUp:=0;
  OvDuration:=0;
 End;
 GuiCapture:=HasListener(lkTree)or(Mode=2);
 ForceBody:=GuiCapture and OptKeepBody;
 CapClear;
 GRunning:=True;
 GLastRefresh:=0;
 GSetStatus(Fr('Test en cours... (E~chap : arre^ter)'));
 GRedrawAll;
 WriteLn;
 Ok:=RunTest;
 GRunning:=False;
 OvThreads:=0;
 OvLoops:=0;
 OvRampUp:=-1;
 OvDuration:=0;
 IgnoreTimers:=False;
 Flush(Output);
 If Not Ok Then Begin
  GStatus:='';
  GRedrawAll;
  GViewFile('Journal d''exe~cution',GLogPath);
  Exit;
 End;
  { Tableau de bord HTML }
 H:=ListenerFile(lkHtml);
 If H<>''Then Begin
  If HtmlReport(H)Then Begin
   WriteLn('Rapport HTML : ',H);
   If OptOpenHtml Then OpenInBrowser(H);
  End;
 End;
 If HtmlName<>''Then If HtmlReport(HtmlName)Then;
 GStatus:=Fr('Test termine~ : ')+IStr(Total.Count)+Fr(' e~chantillon(s), ')+RStr(StatErrPct(Total),2)+
          Fr('% d''erreurs, dure~e ')+FmtDuration(TestEndMs);
 If Mode=2 Then GStatus:=Fr('Validation termine~e : ')+IStr(Total.Count)+Fr(' e~chantillon(s), ')+
                         IStr(Total.Errors)+' erreur(s)';
 GRedrawAll;
 GStatus:='';
 If GQuit Then Exit;
 If(Mode=2)and Not GTreeHas(nkListener,'TREE')Then Begin
  GInfo('Validation termine~e : '+IStr(Total.Count)+' e~chantillon(s), '+IStr(Total.Errors)+
        ' erreur(s).|Ajoutez un arbre de re~sultats pour examiner le de~tail des re~ponses.');
 End;
End;

 { Evenement recu pendant l'execution du test }
Procedure GRunEvent(Var E:TGEvent);Forward;

Procedure GuiPump;
Var
 E:TGEvent;
 T:Real;
Begin
 If GPumpBusy or Not GRunning Then Exit;
 GPumpBusy:=True;
 While GuPoll(E)do GRunEvent(E);
 T:=NowMs;
 If(T-GLastRefresh>=500)or(T<GLastRefresh)Then Begin
  GLastRefresh:=T;
  GuBegin;
  GDrawRunBox;
  GDrawStatus;
  If(GSel<>NIL)and(GSel^.Kind=nkListener)Then GDrawView;
  GuEnd;
 End;
 GPumpBusy:=False;
End;

{ --- Etat des commandes ------------------------------------------------ }

Function GFieldActive:Boolean;
Begin
 GFieldActive:=(GFocus=1)and(EdForm=PanelForm)and(PanelForm^.Focus>0)and
               (PanelForm^.F[PanelForm^.Focus].Kind in[fkText,fkNum,fkFile,fkMemo]);
End;

Function GCmdEnabled(Cmd:Word):Boolean;
Var
 R:Boolean;
Begin
 If GRunning Then Begin
  GCmdEnabled:=Cmd in[cmStop,cmShutdown];
  Exit;
 End;
 R:=True;
 Case Cmd of
  cmReload:R:=GFileName<>'';
  cmUndo:R:=GUndoN>0;
  cmRedo:R:=GRedoN>0;
  cmCut,cmDelete:R:=GFieldActive or((GSel<>NIL)and(GSel<>GRoot));
  cmCopy:R:=GFieldActive or(GSel<>NIL);
  cmPaste:R:=GFieldActive or(GPasteParent<>NIL);
  cmDup:R:=(GSel<>NIL)and(GSel<>GRoot)and GCanContain(GSel^.Parent,GSel^.Kind,NIL);
  cmToggle:R:=(GSel<>NIL)and(GSel<>GRoot);
  cmRename:R:=GHasName(GSel);
  cmMoveUp:R:=(GSel<>NIL)and(GSel<>GRoot)and(GPrev(GSel)<>NIL);
  cmMoveDown:R:=(GSel<>NIL)and(GSel<>GRoot)and(GSel^.Next<>NIL);
  cmFindNext,cmClearFind:R:=GFindText<>'';
  cmStartGroup:R:=GGroupOf(GSel)<>NIL;
  cmStop,cmShutdown:R:=False;
  cmCharts,cmHtml,cmExportCsv,cmTextReport,cmLstCsv,cmLstCopy,cmLstGenHtml:R:=HaveResults;
  cmClear,cmLstClear:R:=HaveResults or(CapN>0);
  cmLstOpenFile:R:=(GSel<>NIL)and GFileExists(GGet(GSel,'FILE'));
  cmAdd+1..cmAdd+MaxTpl:R:=GAddParent(TplKind[Cmd-cmAdd])<>NIL;
  cmWrap+1..cmWrap+MaxTpl:R:=(GSel<>NIL)and GIsStep(GSel^.Kind)and(GSel^.Parent<>NIL)and
                              GCanContain(GSel^.Parent,TplKind[Cmd-cmWrap],NIL);
  cmRecent..cmRecent+MaxRecent-1:R:=Cmd-cmRecent<GRecentN;
 End;
 GCmdEnabled:=R;
End;

Function GCmdChecked(Cmd:Word):Boolean;
Begin
 Case Cmd of
  cmOptToolbar:GCmdChecked:=OptToolbar;
  cmOptOpenHtml:GCmdChecked:=OptOpenHtml;
  cmOptKeepBody:GCmdChecked:=OptKeepBody;
  cmOptConfirm:GCmdChecked:=OptConfirm;
  Else GCmdChecked:=(GListCur>0)and(Cmd=cmItem+GListCur);
 End;
End;

{ --- Menus contextuels -------------------------------------------------- }

Procedure GTreeMenu(X,Y:Integer);
Var
 M:Integer;
 R:LongInt;
Begin
 If GSel=NIL Then Exit;
 M:=MDyn;
 MSub(M,'Ajouter',mnAdd);
 If GIsStep(GSel^.Kind)Then MSub(M,'Inse~rer comme parent',mnWrap);
 MSep(M);
 MAdd(M,'Couper','Ctrl+X',cmCut);
 MAdd(M,'Copier','Ctrl+C',cmCopy);
 MAdd(M,'Coller','Ctrl+V',cmPaste);
 MAdd(M,'Dupliquer','Ctrl+D',cmDup);
 MAdd(M,'Supprimer','Suppr',cmDelete);
 MSep(M);
 If GHasName(GSel)Then MAdd(M,'Renommer','F2',cmRename);
 If GSel<>GRoot Then Begin
  If GSel^.Off Then MAdd(M,'Activer','Ctrl+T',cmToggle)
               Else MAdd(M,'De~sactiver','Ctrl+T',cmToggle);
  MAdd(M,'Monter','Ctrl+Haut',cmMoveUp);
  MAdd(M,'Descendre','Ctrl+Bas',cmMoveDown);
 End;
 MSep(M);
 MAdd(M,'Tout de~plier','*',cmExpandAll);
 MAdd(M,'Tout replier','',cmCollapseAll);
 If GGroupOf(GSel)<>NIL Then Begin
  MSep(M);
  MAdd(M,'De~marrer ce groupe','',cmStartGroup);
  MAdd(M,'Valider (1 unite~, 1 ite~ration)','F7',cmValidate);
 End;
 If GSel^.Kind=nkListener Then Begin
  MSep(M);
  MAdd(M,'Graphiques (plein e~cran)','Ctrl+G',cmCharts);
  MAdd(M,'Effacer les re~sultats','Ctrl+E',cmClear);
 End;
 If GSel=GRoot Then Begin
  MSep(M);
  MAdd(M,'Ve~rifier le plan','',cmCheckPlan);
  MAdd(M,'Afficher le plan (texte)','Ctrl+P',cmPlanText);
 End;
 R:=GPopup(M,X,Y,0);
 If R>0 Then GExec(R);
End;

Procedure GAddMenuAt(X,Y:Integer);
Var
 R:LongInt;
Begin
 R:=GPopup(mnAdd,X,Y,0);
 If R>0 Then GExec(R);
End;

{ --- Vues des recepteurs : clavier, souris, presse-papiers ------------ }

Procedure GTableCopy;
Var
 L:PItem;
 I,C,NC:Integer;
 Agg:Boolean;
 S:String;
 V:TRowVals;
Begin
 Agg:=(GSel<>NIL)and(GLstType(GSel)=lkAggregate);
 NC:=TblCols(Agg);
 L:=NIL;
 S:='';
 For C:=1 to NC do Begin
  If C>1 Then S:=S+#9;
  S:=S+TblHead(Agg,C);
 End;
 AddItem(L,0,S,'','','',0);
 For I:=1 to LabelCount+1 do Begin
  If I<=LabelCount Then TblRow(Agg,Labels[I],I,V)
                   Else TblRow(Agg,Total,0,V);
  S:='';
  For C:=1 to NC do Begin
   If C>1 Then S:=S+#9;
   S:=S+V[C-1];
  End;
  AddItem(L,0,S,'','','',0);
 End;
 ClipSetLines(L);
 FreeItems(L);
 GSetStatus(Fr('Tableau copie~ dans le presse-papiers.'));
 GStatus:='';
End;

Procedure GResCopy;
Var
 L:PItem;
 I:Integer;
Begin
 L:=NIL;
 For I:=1 to ResLnN do AddItem(L,0,PS(ResLn[I]),'','','',0);
 ClipSetLines(L);
 FreeItems(L);
End;

Function GViewKey(K:Word):Boolean;
Var
 T:Byte;
 Rows:Integer;
Begin
 GViewKey:=True;
 T:=GLstType(GSel);
 Case T of
  lkSummary,lkAggregate:Begin
   Case K of
    kbUp:Dec(GTblSel);
    kbDown:Inc(GTblSel);
    kbHome:GTblSel:=1;
    kbEnd:GTblSel:=LabelCount+1;
    kbPgUp:Dec(GTblSel,10);
    kbPgDn:Inc(GTblSel,10);
    3:GTableCopy;
    Else GViewKey:=False;
   End;
   If GTblSel<1 Then GTblSel:=1;
   If GTblSel>LabelCount+1 Then GTblSel:=LabelCount+1;
   Rows:=(GMainY2-4-GViewY1-GuRowH-4)div GuRowH;
   If GTblSel<GTblTop Then GTblTop:=GTblSel;
   If GTblSel>GTblTop+Rows-1 Then GTblTop:=GTblSel-Rows+1;
  End;
  lkTree:Begin
   Case K of
    kbUp:Dec(GResSel);
    kbDown:Inc(GResSel);
    kbHome:GResSel:=1;
    kbEnd:GResSel:=CapN;
    kbLeft:If GResTab>1 Then Dec(GResTab);
    kbRight:If GResTab<3 Then Inc(GResTab);
    kbPgUp:Dec(GResTxtTop,10);
    kbPgDn:Inc(GResTxtTop,10);
    3:GResCopy;
    Else GViewKey:=False;
   End;
   If(K=kbLeft)or(K=kbRight)Then ResFor:=NIL;
   If GResSel>CapN Then GResSel:=CapN;
   If(GResSel<1)and(CapN>0)Then GResSel:=1;
   Rows:=(GMainY2-4-GViewY1-2)div GuRowH;
   If(GResSel>0)and(GResSel<GResTop)Then GResTop:=GResSel;
   If GResSel>GResTop+Rows-1 Then GResTop:=GResSel-Rows+1;
  End;
  lkGraph:Begin
   Case K of
    kbLeft,kbUp:Dec(GChartKind);
    kbRight,kbDown:Inc(GChartKind);
    kbEnter:GChartScreen(GChartKind);
    Else GViewKey:=False;
   End;
   If GChartKind<1 Then GChartKind:=gkLast;
   If GChartKind>gkLast Then GChartKind:=1;
  End;
  Else GViewKey:=False;
 End;
 If GViewKey Then GDrawView;
End;

Procedure GViewMouse(Var E:TGEvent);
Var
 T:Byte;
 Rows,I,LX2,TX1,TY1,X,W,M:Integer;
 R:LongInt;
Begin
 T:=GLstType(GSel);
 GFocus:=2;
 Case T of
  lkSummary,lkAggregate:Begin
   Rows:=(GMainY2-4-GViewY1-GuRowH-4)div GuRowH;
   If E.X>=GuW-18 Then Begin
    Case GuScrollHit(GuW-18,GViewY1,GuW-6,GMainY2-4,E.Y,GTblTop-1,Rows,LabelCount+1)of
     1:Dec(GTblTop);
     2:Dec(GTblTop,Rows);
     4:Inc(GTblTop,Rows);
     5:Inc(GTblTop);
     3:GTblTop:=GuScrollPos(GViewY1,GMainY2-4,12,E.Y,Rows,LabelCount+1)+1;
    End;
   End
    Else
   If E.Y>GViewY1+GuRowH+2 Then Begin
    I:=GTblTop+(E.Y-GViewY1-GuRowH-3)div GuRowH;
    If(I>=1)and(I<=LabelCount+1)Then GTblSel:=I;
   End;
   If(E.Btn=2)and Not GRunning Then Begin
    GDrawView;
    M:=MDyn;
    MAdd(M,'Copier le tableau','Ctrl+C',cmLstCopy);
    MAdd(M,'Enregistrer (CSV)...','',cmLstCsv);
    MAdd(M,'Effacer les re~sultats','',cmLstClear);
    R:=GPopup(M,E.X,E.Y,0);
    If R>0 Then GExec(R);
    Exit;
   End;
  End;
  lkTree:Begin
   GResGeom(LX2,TX1,TY1);
   If E.X<=LX2 Then Begin
    Rows:=(GMainY2-4-GViewY1-2)div GuRowH;
    If E.X>=LX2-12 Then Begin
     Case GuScrollHit(LX2-12,GViewY1,LX2,GMainY2-4,E.Y,GResTop-1,Rows,MaxL(CapN,1))of
      1:Dec(GResTop);
      2:Dec(GResTop,Rows);
      4:Inc(GResTop,Rows);
      5:Inc(GResTop);
      3:GResTop:=GuScrollPos(GViewY1,GMainY2-4,12,E.Y,Rows,MaxL(CapN,1))+1;
     End;
    End
     Else
    Begin
     I:=GResTop+(E.Y-GViewY1-2)div GuRowH;
     If(I>=1)and(I<=CapN)Then GResSel:=I;
    End;
   End
    Else
   If E.Y<TY1 Then Begin
    X:=TX1;
    For I:=1 to 3 do Begin
     Case I of
      1:W:=Length(Fr('Re~sultat'))*8+16;
      2:W:=Length(Fr('Reque^te'))*8+16;
      Else W:=Length(Fr('Re~ponse'))*8+16;
     End;
     If(E.X>=X)and(E.X<=X+W)Then Begin
      GResTab:=I;
      ResFor:=NIL;
     End;
     Inc(X,W+2);
    End;
   End
    Else
   If E.X>=GuW-18 Then Begin
    Rows:=(GMainY2-4-TY1-4)div 11;
    Case GuScrollHit(GuW-18,TY1,GuW-6,GMainY2-4,E.Y,GResTxtTop-1,Rows,MaxL(ResLnN,1))of
     1:Dec(GResTxtTop);
     2:Dec(GResTxtTop,Rows);
     4:Inc(GResTxtTop,Rows);
     5:Inc(GResTxtTop);
     3:GResTxtTop:=GuScrollPos(TY1,GMainY2-4,12,E.Y,Rows,MaxL(ResLnN,1))+1;
    End;
   End;
   If(E.Btn=2)and Not GRunning Then Begin
    GDrawView;
    M:=MDyn;
    MAdd(M,'Copier le de~tail','Ctrl+C',cmCopy);
    MAdd(M,'Effacer','',cmLstClear);
    R:=GPopup(M,E.X,E.Y,0);
    If R=cmCopy Then GResCopy Else
    If R>0 Then GExec(R);
    Exit;
   End;
  End;
  lkGraph:If Not GRunning Then GChartScreen(GChartKind);
 End;
 GDrawView;
End;

{ --- Arbre : clavier et souris ----------------------------------------- }

Procedure GTreeKey(K:Word;Sh:Byte);
Var
 I,R:Integer;
 N:PGNode;
Begin
 GBuildVis;
 I:=GVisIndex(GSel);
 R:=GTreeRows;
 N:=GSel;
 Case K of
  kbUp:If I>1 Then N:=GVis[I-1];
  kbDown:If I<GVisN Then N:=GVis[I+1];
  kbPgUp:N:=GVis[MaxL(1,I-R+1)];
  kbPgDn:N:=GVis[MinL(GVisN,I+R-1)];
  kbHome:N:=GVis[1];
  kbEnd:N:=GVis[GVisN];
  kbLeft,Ord('-'):If(GSel^.First<>NIL)and GSel^.Open Then Begin
   GSel^.Open:=False;
   GDrawTree;
   Exit;
  End
   Else
  If(K=kbLeft)and(GSel^.Parent<>NIL)Then N:=GSel^.Parent;
  kbRight,Ord('+'):If(GSel^.First<>NIL)and Not GSel^.Open Then Begin
   GSel^.Open:=True;
   GDrawTree;
   Exit;
  End
   Else
  If(K=kbRight)and(GSel^.First<>NIL)Then N:=GSel^.First;
  32:If GSel^.First<>NIL Then Begin
   GSel^.Open:=Not GSel^.Open;
   GDrawTree;
   Exit;
  End;
  Ord('*'):Begin
   GExpandAll(True);
   Exit;
  End;
 End;
 If N<>GSel Then GSelect(N);
End;

Procedure GTreeMouse(Var E:TGEvent);
Var
 R,I,X:Integer;
 N:PGNode;
 Ev:TGEvent;
 Inside:Boolean;
Begin
 GBuildVis;
 R:=GTreeRows;
 If GFocus<>0 Then Begin
  GFormBlur(PanelForm);
  GFocus:=0;
 End;
 If E.X>=GSplit-13 Then Begin
  Case GuScrollHit(GSplit-13,GMainY1,GSplit-1,GMainY2,E.Y,GTreeTop-1,R,MaxL(GVisN,1))of
   1:Dec(GTreeTop);
   2:Dec(GTreeTop,R);
   4:Inc(GTreeTop,R);
   5:Inc(GTreeTop);
   3:GTreeTop:=GuScrollPos(GMainY1,GMainY2,12,E.Y,R,MaxL(GVisN,1))+1;
  End;
  If GTreeTop>GVisN-R+1 Then GTreeTop:=GVisN-R+1;
  If GTreeTop<1 Then GTreeTop:=1;
  GDrawTree;
  Exit;
 End;
 I:=GTreeTop+(E.Y-GMainY1-2)div GTRowH;
 If(I<1)or(I>GVisN)Then Begin
  GDrawTree;
  Exit;
 End;
 N:=GVis[I];
 X:=4+GVisD[I]*16;
  { Case de depliage }
 If(N^.First<>NIL)and(E.X>=X-2)and(E.X<=X+10)and(E.Btn=1)Then Begin
  N^.Open:=Not N^.Open;
  GDrawTree;
  Exit;
 End;
 If N<>GSel Then GSelect(N)
            Else GDrawTree;
 If E.Btn=2 Then Begin
  If Not GRunning Then GTreeMenu(E.X,E.Y);
  Exit;
 End;
 If E.Dbl Then Begin
  If N^.First<>NIL Then Begin
   N^.Open:=Not N^.Open;
   GDrawTree;
  End
   Else
  If Not GRunning and GHasName(N)Then GRename;
  Exit;
 End;
 If GRunning Then Exit;
  { Glisser-deposer }
 GDragNode:=N;
 GDragging:=False;
 Repeat
  GuWait(Ev);
  If Ev.What=evMove Then Begin
   If Not GDragging and((Abs(Ev.X-E.X)>4)or(Abs(Ev.Y-E.Y)>4))Then GDragging:=True;
   If GDragging Then Begin
    I:=GTreeTop+(Ev.Y-GMainY1-2)div GTRowH;
    N:=NIL;
    If(Ev.X<GSplit)and(I>=1)and(I<=GVisN)and(I-GTreeTop<R)Then N:=GVis[I];
    If(N<>NIL)and Not GDropOk(GDragNode,N,Inside)Then N:=NIL;
    If N<>GDropTarget Then Begin
     GDropTarget:=N;
     GDrawTree;
     If N<>NIL Then Begin
      If Inside Then GSetStatus(Fr('De~poser dans "')+Fr(GLabel(N))+'"')
                Else GSetStatus(Fr('De~poser apre`s "')+Fr(GLabel(N))+'"');
     End
      Else
     GSetStatus(Fr('De~placement impossible a` cet endroit'));
    End;
    If(Ev.Y<GMainY1+4)and(GTreeTop>1)Then Begin
     Dec(GTreeTop);
     GDrawTree;
    End;
    If(Ev.Y>GMainY2-4)and(GTreeTop<GVisN-R+1)Then Begin
     Inc(GTreeTop);
     GDrawTree;
    End;
   End;
  End;
 Until(Ev.What=evUp)or(Ev.What=evKey);
 N:=GDropTarget;
 GDropTarget:=NIL;
 GStatus:='';
 If GDragging and(Ev.What=evUp)and(N<>NIL)Then GDropNode(GDragNode,N)
  Else
 Begin
  GDrawTree;
  GDrawStatus;
 End;
 GDragging:=False;
 GDragNode:=NIL;
End;

Procedure GSplitMouse;
Var
 Ev:TGEvent;
Begin
 Repeat
  GuWait(Ev);
  If Ev.What=evMove Then Begin
   GuBegin;
   GDrawSplitter;
   GuLine(Ev.X,GMainY1,Ev.X,GMainY2,ucDark);
   GuEnd;
  End;
 Until(Ev.What=evUp)or(Ev.What=evKey);
 If Ev.What=evUp Then GSplit:=Ev.X;
 GRedrawAll;
End;

Procedure GToolbarMouse(I:Integer);
Var
 Ev:TGEvent;
 In_:Boolean;
Begin
 If Not GCmdEnabled(TbCmd[I])Then Exit;
 If GRunning Then Begin
  GExec(TbCmd[I]);
  Exit;
 End;
 GDrawTbButton(I,True);
 Repeat
  GuWait(Ev);
 Until(Ev.What=evUp)or(Ev.What=evKey);
 In_:=GuIn(Ev.X,Ev.Y,TbX1[I],18,TbX2[I],GTbY2-2)or(Ev.What=evKey);
 GDrawTbButton(I,False);
 If In_ Then Begin
  If TbCmd[I]=cmAddMenu Then GAddMenuAt(TbX1[I],GTbY2)
                        Else GExec(TbCmd[I]);
 End;
End;

Procedure GHover(X,Y:Integer);
Var
 I,Old:Integer;
Begin
 I:=GTbAt(X,Y);
 If I=GTbHot Then Exit;
 Old:=GTbHot;
 GTbHot:=I;
 GuBegin;
 If Old>0 Then GDrawTbButton(Old,False);
 If I>0 Then Begin
  GDrawTbButton(I,False);
  GStatus:=Fr(TbTip[I]);
 End
  Else
 GStatus:='';
 GDrawStatus;
 GuEnd;
End;

{ --- Execution des commandes ------------------------------------------- }

Procedure GFocusPanel;
Begin
 If(GSel=NIL)or(PanelForm^.N=0)Then Exit;
 GFocus:=1;
 GDrawTreeRow(GVisIndex(GSel));
 PanelForm^.Focus:=0;
 If Not GFormNext(PanelForm,1)Then GFocus:=0;
 GDrawTree;
End;

Procedure GListenerCmd(Cmd:Word);
Var
 S:String;
Begin
 Case Cmd of
  cmLstClear:Begin
   If GLstType(GSel)=lkTree Then CapClear
    Else
   Begin
    ClearResults;
    CapClear;
   End;
   GRedrawAll;
  End;
  cmLstCopy:GTableCopy;
  cmLstCsv,cmExportCsv:Begin
   S:='agrege.csv';
   If GFileDialog('Exporter le rapport agre~ge~','CSV',True,S)Then Begin
    If WriteAggregateCsv(S)Then GInfo('Rapport enregistre~ :|'+S)
                           Else GError('Impossible de cre~er '+S);
   End;
  End;
  cmLstGenHtml,cmHtml:Begin
   If(Cmd=cmLstGenHtml)and(GSel<>NIL)Then S:=GGet(GSel,'FILE')
                                     Else S:='';
   If(S='')or(Cmd=cmHtml)Then Begin
    If S=''Then S:='rapport.html';
    If Not GFileDialog('Tableau de bord HTML','HTML;HTM',True,S)Then Exit;
   End;
   If HtmlReport(S)Then Begin
    GSetStatus(Fr('Tableau de bord cre~e~ : ')+S);
    GStatus:='';
    OpenInBrowser(S);
   End
    Else
   GError('Impossible de cre~er '+S);
  End;
  cmLstOpenFile:GViewFile(GGet(GSel,'FILE'),GGet(GSel,'FILE'));
 End;
End;

Procedure GExec(Cmd:Word);
Var
 S:String;
 N:PGNode;
Begin
 If GRunning Then Begin
  Case Cmd of
   cmStop:If StopSignal=0 Then StopSignal:=1
                          Else StopSignal:=2;
   cmShutdown:StopSignal:=2;
  End;
  Exit;
 End;
 If Not GCmdEnabled(Cmd)Then Exit;
 Case Cmd of
  cmNew:If GConfirmSave Then Begin
   GSetRoot(GTplPlan(0));
   GFileName:='';
   GRedrawAll;
  End;
  cmOpen:GOpen;
  cmMerge:GMerge;
  cmReload:If GConfirmSave Then Begin
   GModified:=False;
   GOpenFile(GFileName);
  End;
  cmSave:GSave(False);
  cmSaveAs:GSave(True);
  cmExportJmx:Begin
   S:=GFileName;
   If S=''Then S:='plan.jmx'
          Else S:=Copy(S,1,Length(S)-Length(GExtOf(S)))+'jmx';
   If GFileDialog('Exporter au format JMeter','JMX',True,S)Then GSaveTo(S);
  End;
  cmPlanText:If GCompile(GRoot,False)Then Begin
   GCapBegin;
   PrintPlan;
   GCapEnd;
   GCapShow('Plan de test');
  End;
  cmQuit:If GConfirmSave Then GQuit:=True;
  cmUndo:GUndo;
  cmRedo:GRedo;
  cmCut:If Not GFieldCmd(cmCut)Then GCutNode;
  cmCopy:If Not GFieldCmd(cmCopy)Then GCopyNode;
  cmPaste:If Not GFieldCmd(cmPaste)Then GPasteNode;
  cmDelete:If Not GFieldCmd(cmDelete)Then GDeleteNode(True);
  cmDup:GDupNode;
  cmRename:GRename;
  cmToggle:GToggle;
  cmMoveUp:GMoveNode(-1);
  cmMoveDown:GMoveNode(1);
  cmExpandAll:GExpandAll(True);
  cmCollapseAll:GExpandAll(False);
  cmAddMenu:GAddMenuAt(GSplit div 2,GMainY1+20);
  cmContext:GTreeMenu(GSplit div 2,GMainY1+20+(GVisIndex(GSel)-GTreeTop)*GTRowH);
  cmFind:GFind;
  cmFindNext:GFindNext;
  cmReplace:GReplace;
  cmClearFind:GClearFind;
  cmStart:GRun(0);
  cmStartNoPause:GRun(1);
  cmValidate:GRun(2);
  cmStartGroup:GRun(3);
  cmClear:Begin
   ClearResults;
   CapClear;
   GRedrawAll;
  End;
  cmOverrides:GOverridesDlg;
  cmCheckPlan:GCompile(GRoot,True);
  cmCharts:GChartScreen(0);
  cmLoadJtl:Begin
   S:='';
   If GFileDialog('Charger un fichier de re~sultats','JTL;CSV',False,S)Then Begin
    GCapBegin;
    If LoadJtl(S)Then Begin
     GCapEnd;
     CapClear;
     GSetStatus(Fr('Re~sultats charge~s : ')+S);
     GStatus:='';
     GRedrawAll;
    End
     Else
    Begin
     GCapEnd;
     GCapShow('Chargement des re~sultats');
    End;
   End;
  End;
  cmHtml,cmExportCsv,cmLstClear..cmLstOpenFile:GListenerCmd(Cmd);
  cmTextReport:Begin
   GCapBegin;
   ShowReport;
   GCapEnd;
   GCapShow('Rapport de synthe`se');
  End;
  cmLog:Begin
   Flush(Output);
   GViewFile('Journal d''exe~cution',GLogPath);
  End;
  cmTpl..cmTpl+3:If GConfirmSave Then Begin
   GSetRoot(GTplPlan(Cmd-cmTpl));
   GFileName:='';
   GModified:=Cmd<>cmTpl;
   GRedrawAll;
  End;
  cmTpl+4,cmSamplePlan:If GConfirmSave Then Begin
   S:=GTempDir+'pmexemple.pmt';
   GCapBegin;
   If WriteSamplePlan(S)Then;
   GCapEnd;
   N:=GReadFile(S);
   If N<>NIL Then Begin
    GSetRoot(N);
    GFileName:='';
    GModified:=True;
    GRedrawAll;
   End;
  End;
  cmRecent..cmRecent+MaxRecent-1:If GConfirmSave Then GOpenFile(GRecent[Cmd-cmRecent+1]);
  cmPrefs:GPrefsDlg;
  cmOptToolbar:Begin
   OptToolbar:=Not OptToolbar;
   GSavePrefs;
   GRedrawAll;
  End;
  cmOptOpenHtml:OptOpenHtml:=Not OptOpenHtml;
  cmOptKeepBody:OptKeepBody:=Not OptKeepBody;
  cmOptConfirm:OptConfirm:=Not OptConfirm;
  cmFunctions:GFunctionsDlg;
  cmWizard:GWizard;
  cmHelp:GHelp(0);
  cmKeys:GHelp(1);
  cmCmdLine:GHelp(2);
  cmWeb:OpenInBrowser('https://www.gladir.com/dev-cools');
  cmAbout:GAbout;
  cmChart..cmChart+gkLast-1:Begin
   GChartKind:=Cmd-cmChart+1;
   GDrawView;
  End;
  cmAdd+1..cmAdd+MaxTpl:GAddTpl(Cmd-cmAdd);
  cmWrap+1..cmWrap+MaxTpl:GWrapTpl(Cmd-cmWrap);
 End;
 If Cmd in[cmOptOpenHtml,cmOptKeepBody,cmOptConfirm]Then GSavePrefs;
End;

{ --- Evenements --------------------------------------------------------- }

Function GAltMenu(K:Word):Integer;
Begin
 Case K of
  $2100:GAltMenu:=1;
  $1200:GAltMenu:=2;
  $1300:GAltMenu:=3;
  $2D00:GAltMenu:=4;
  $1F00:GAltMenu:=5;
  $1800:GAltMenu:=6;
  $1400:GAltMenu:=7;
  $1E00:GAltMenu:=8;
  Else GAltMenu:=0;
 End;
End;

 { Raccourcis globaux. Retourne la commande ou 0. }
Function GShortcut(K:Word;Sh:Byte):Word;
Var
 C:Word;
Begin
 C:=0;
 Case K of
  14:C:=cmNew;
  15:C:=cmOpen;
  19:C:=cmSave;
  17:C:=cmQuit;
  26:C:=cmUndo;
  25:C:=cmRedo;
  4:C:=cmDup;
  20:C:=cmToggle;
  6:C:=cmFind;
  kbF3:C:=cmFindNext;
  18:C:=cmStart;
  kbF6:C:=cmStartNoPause;
  kbF7:C:=cmValidate;
  5:C:=cmClear;
  7:C:=cmCharts;
  12:C:=cmLog;
  16:C:=cmPlanText;
  kbF1:C:=cmHelp;
  kbCtrlUp:C:=cmMoveUp;
  kbCtrlDown:C:=cmMoveDown;
 End;
 GShortcut:=C;
End;

Procedure GMainKey(Var E:TGEvent);
Var
 K:Word;
 R:LongInt;
 C:Word;
Begin
 K:=E.Key;
 If K=kbClosed Then Begin
  GQuit:=True;
  Exit;
 End;
 If(K=kbF10)and((E.Shift and ssShift)<>0)Then K:=kbF11;
 Case K of
  kbF10,kbF12:Begin
   C:=GMenuBarRun(1);
   If C>0 Then GExec(C);
   Exit;
  End;
  kbF11:Begin
   If GFocus=1 Then Begin
    If(PanelForm^.Focus>0)Then
     GFieldMenu(PanelForm,PanelForm^.Focus,PanelForm^.F[PanelForm^.Focus].X+20,
                PanelForm^.F[PanelForm^.Focus].Y+16);
   End
    Else
   GExec(cmContext);
   Exit;
  End;
  kbF5:Begin
   GRedrawAll;
   Exit;
  End;
 End;
 If GAltMenu(K)>0 Then Begin
  C:=GMenuBarRun(GAltMenu(K));
  If C>0 Then GExec(C);
  Exit;
 End;
  { Panneau des proprietes }
 If GFocus=1 Then Begin
  Case K of
   kbEsc:Begin
    GFormBlur(PanelForm);
    GFocus:=0;
    GDrawTree;
    Exit;
   End;
   kbTab,kbShiftTab:Begin
    If(K=kbShiftTab)or((E.Shift and ssShift)<>0)Then Begin
     If Not GFormNext(PanelForm,-1)Then Begin
      GFormBlur(PanelForm);
      GFocus:=0;
      GDrawTree;
     End;
    End
     Else
    If Not GFormNext(PanelForm,1)Then Begin
     GFormBlur(PanelForm);
     If GViewY1>0 Then GFocus:=2
                  Else GFocus:=0;
     GDrawTree;
     GDrawView;
    End;
    Exit;
   End;
  End;
  R:=GFormKey(PanelForm,K,E.Shift);
  If R>=frCmd Then Begin
   GExec(R-frCmd);
   Exit;
  End;
  If R<>frNone Then Exit;
  If(K=kbUp)or(K=kbDown)Then Begin
   If K=kbUp Then GFormNext(PanelForm,-1)
             Else GFormNext(PanelForm,1);
   Exit;
  End;
 End
  Else
 If GFocus=2 Then Begin
  Case K of
   kbTab,kbShiftTab,kbEsc:Begin
    GFocus:=0;
    GDrawTree;
    GDrawView;
    Exit;
   End;
  End;
  If GViewKey(K)Then Exit;
 End
  Else
 Begin
   { Arbre }
  Case K of
   kbEnter,kbTab:Begin
    GFocusPanel;
    Exit;
   End;
   kbDel:Begin
    GExec(cmDelete);
    Exit;
   End;
   kbIns:Begin
    GExec(cmAddMenu);
    Exit;
   End;
   kbF2:Begin
    GExec(cmRename);
    Exit;
   End;
   24:Begin
    GExec(cmCut);
    Exit;
   End;
   3:Begin
    GExec(cmCopy);
    Exit;
   End;
   22:Begin
    GExec(cmPaste);
    Exit;
   End;
   8:Begin
    GExec(cmReplace);
    Exit;
   End;
   kbUp,kbDown,kbPgUp,kbPgDn,kbHome,kbEnd,kbLeft,kbRight,32,Ord('+'),Ord('-'),Ord('*'):Begin
    GTreeKey(K,E.Shift);
    Exit;
   End;
  End;
 End;
 C:=GShortcut(K,E.Shift);
 If C>0 Then GExec(C);
End;

Procedure GMainMouse(Var E:TGEvent);
Var
 I:Integer;
 R:LongInt;
 C:Word;
Begin
 If E.What<>evDown Then Exit;
 I:=GMenuBarAt(E.X,E.Y);
 If I>0 Then Begin
  C:=GMenuBarRun(I);
  If C>0 Then GExec(C);
  Exit;
 End;
 I:=GTbAt(E.X,E.Y);
 If I>0 Then Begin
  GToolbarMouse(I);
  Exit;
 End;
 If(E.Y<GMainY1)or(E.Y>GMainY2)Then Exit;
 If(E.X>=GSplit)and(E.X<=GSplit+3)Then Begin
  GSplitMouse;
  Exit;
 End;
 If E.X<GSplit Then Begin
  GTreeMouse(E);
  Exit;
 End;
  { Panneau }
 If(GViewY1>0)and(E.Y>=GViewY1)and(GSel<>NIL)and(GSel^.Kind=nkListener)Then Begin
  If GFocus=1 Then GFormBlur(PanelForm);
  GViewMouse(E);
  GDrawTree;
  Exit;
 End;
 If GFocus=2 Then Begin
  GFocus:=0;
  GDrawView;
 End;
 R:=GFormMouse(PanelForm,E);
 If R<>frNone Then Begin
  If GFocus<>1 Then Begin
   GFocus:=1;
   GDrawTree;
  End;
  If R>=frCmd Then GExec(R-frCmd);
 End;
End;

Procedure GRunEvent(Var E:TGEvent);
Var
 I:Integer;
Begin
 Case E.What of
  evKey:Case E.Key of
   kbClosed:Begin
    StopSignal:=2;
    GQuit:=True;
   End;
   kbEsc:If StopSignal=0 Then StopSignal:=1
                         Else StopSignal:=2;
   kbF5:GRedrawAll;
   Else Begin
    If GFocus=2 Then GViewKey(E.Key) Else
    If(E.Key=kbUp)or(E.Key=kbDown)or(E.Key=kbPgUp)or(E.Key=kbPgDn)or(E.Key=kbHome)or(E.Key=kbEnd)or
      (E.Key=kbLeft)or(E.Key=kbRight)or(E.Key=32)Then Begin
     GFocus:=0;
     GTreeKey(E.Key,E.Shift);
    End
     Else
    If E.Key=kbTab Then Begin
     If(GFocus=0)and(GViewY1>0)Then GFocus:=2
                               Else GFocus:=0;
     GDrawTree;
     GDrawView;
    End;
   End;
  End;
  evMove:GHover(E.X,E.Y);
  evDown:Begin
   I:=GTbAt(E.X,E.Y);
   If I>0 Then GToolbarMouse(I) Else
   If(E.Y>=GMainY1)and(E.Y<=GMainY2)Then Begin
    If E.X<GSplit-13 Then GTreeMouse(E) Else
    If(GViewY1>0)and(E.Y>=GViewY1)and(GSel<>NIL)and(GSel^.Kind=nkListener)Then GViewMouse(E);
   End;
  End;
 End;
End;

{ --- Boucle principale -------------------------------------------------- }

Procedure GuiMain(Const FileName:String);
Var
 E:TGEvent;
 {$IFDEF PMWINGUI}
 CW:TWinHandle;
 PL:Array[0..3] of LongWord;
 {$ENDIF}
Begin
 New(PanelForm);
 New(DlgForm);
 New(FileForm);
 FillChar(PanelForm^,SizeOf(TForm),0);
 FillChar(DlgForm^,SizeOf(TForm),0);
 FillChar(FileForm^,SizeOf(TForm),0);
 GBuildMenus;
 GLoadPrefs;
 GRecentMenu;
 GChartKind:=1;
 GResTab:=1;
 GSaveOvThreads:=OvThreads;
 GSaveOvLoops:=OvLoops;
 GSaveOvRampUp:=OvRampUp;
 GSaveOvDuration:=OvDuration;
 GUserNoTimers:=IgnoreTimers;
 GLogPath:=GTempDir+'pmeter-gui.log';
 Assign(Output,GLogPath);
 {$I-}Rewrite(Output);{$I+}
 GLogOk:=IOResult=0;
 WriteLn('PMETER ',PMeterVersion,' - journal de l''interface graphique du ',DateTimeStr);
 If Not GuOpen Then Begin
  {$I-}Close(Output);{$I+}
  If IOResult<>0 Then;
  Assign(Output,'');
  Rewrite(Output);
  WriteLn('Le mode graphique n''est pas disponible : utilisation du menu en mode texte.');
  Menu;
  Exit;
 End;
 {$IFDEF PMWINGUI}
  { Masque la console si elle a ete creee pour ce seul programme }
 CW:=WinGetConsoleWindow;
 If(CW<>0)and(WinGetConsoleProcessList(@PL,4)<=1)Then WinShowWindow(CW,0);
 {$ENDIF}
 GuiActive:=True;
 GBuildToolbar;
 If GSplit=0 Then GSplit:=GuW*36 div 100;
 GLayout;
 GRoot:=NIL;
 If FileName<>''Then GOpenFile(GFullPath(FileName));
 If GRoot=NIL Then Begin
  GSetRoot(GTplPlan(0));
  GFileName:='';
 End;
 GRedrawAll;
 GQuit:=False;
 Repeat
  GuWait(E);
  Case E.What of
   evKey:GMainKey(E);
   evDown:GMainMouse(E);
   evMove:GHover(E.X,E.Y);
  End;
  If GQuit and GModified and GuClosed Then Begin
    { Fenetre fermee : sauvegarde de secours }
   If GWriteFile(GTempDir+'pmeter-recup.pmt',GRoot)Then
    WriteLn('Plan non enregistre sauvegarde dans ',GTempDir,'pmeter-recup.pmt');
  End;
 Until GQuit;
 GuiActive:=False;
 GSavePrefs;
 If Not GuClosed Then GuCloseGraph;
 {$I-}Close(Output);{$I+}
 If IOResult<>0 Then;
 Assign(Output,'');
 Rewrite(Output);
 {$IFDEF PMWINGUI}
 If CW<>0 Then WinShowWindow(CW,5);
 {$ENDIF}
End;

{$ENDIF} { PMGUI }

{ -------------------------------------------------------------------
  Programme principal
  ------------------------------------------------------------------- }

Var
 I,ExitCode_:Integer;
 Param,Key,Value,PlanArg,ReportArg,SaveArg,ExportArg,SampleArg:String;
 CheckOnly,WantHtml,BadParam,Dash,WantGui,WantMenu:Boolean;
 GuiPlan:String;
 P:Integer;

Function NextValue:String;
Begin
 If Value<>''Then NextValue:=Value
  Else
 Begin
  Inc(I);
  NextValue:=ParamStr(I);
 End;
End;

BEGIN
 StepCount:=0;
 GroupCount:=0;
 CsvList:=NIL;
 GlobalHeaders:=NIL;
 Listeners:=NIL;
 LastItem:=NIL;
 IgnoreTimers:=False;
 ForceBody:=False;
 VarCount:=0;
 PlanLoaded:=False;
 VUCount:=0;
 FillChar(Blocks,SizeOf(Blocks),0);
 FillChar(VUs,SizeOf(VUs),0);
 Hist:=NIL;
 RecvTmp:=NIL;
 SampleCount:=0;
 StopSignal:=0;
 GlobalCounter:=0;
 TimerBase:=0;
 {$IFDEF PMNET}
  NetReady:=False;
  DnsCount:=0;
 {$ENDIF}
 {$IFDEF WINDOWS}
  QpcFreq:=0;
  WinInet:=0;
 {$ENDIF}
 {$IFDEF UNIX}
  SslLoaded:=False;
  SslTried:=False;
 {$ENDIF}
 {$IFNDEF WINDOWS}
  {$IFNDEF UNIX}
   LastRawMs:=0;
   DayOffsetMs:=0;
  {$ENDIF}
 {$ENDIF}
 ResetPlanDefaults;
 ClearResults;
 Randomize;
 JtlName:='';
 LogName:='';
 HtmlName:='';
 CsvName:='';
 Verbose:=False;
 Quiet:=False;
 NoChart:=False;
 ShowGraph:=False;
 OpenReport:=False;
 SummaryInterval:=5;
 MaxErrPct:=-1;
 MaxAvgMs:=-1;
 OvThreads:=0;
 OvLoops:=0;
 OvRampUp:=-1;
 OvDuration:=0;
 QThreads:=1;
 QCount:=0;
 QRampUp:=0;
 QDuration:=0;
 QThink:=0;
 QTimeout:=0;
 QMethod:='GET';
 QData:='';
 QAssert:='';
 QContains:='';
 QHeaders:=NIL;
 QTargets:=NIL;
 QExecParams:='';
 VarOverrides:=NIL;
 PlanArg:='';
 ReportArg:='';
 SaveArg:='';
 ExportArg:='';
 SampleArg:='';
 CheckOnly:=False;
 WantHtml:=False;
 BadParam:=False;
 WantGui:=False;
 WantMenu:=False;
 GuiPlan:='';
 ExitCode_:=0;
 If ParamCount=0 Then Begin
  {$IFDEF PMGUI}
   GuiMain('');
  {$ELSE}
   Menu;
  {$ENDIF}
  Halt(0);
 End;
 If(ParamStr(1)='/?')or(ParamStr(1)='--help')or(ParamStr(1)='-h')or(UpStr(ParamStr(1))='/HELP')Then Begin
  ShowHelp;
  Halt(0);
 End;
 I:=1;
 While I<=ParamCount do Begin
  Param:=ParamStr(I);
  If(Length(Param)>1)and(Param[1]in['/','-'])Then Begin
   Dash:=(Param[1]='-')and(Param[2]<>'-');
   Delete(Param,1,1);
   If(Param<>'')and(Param[1]='-')Then Delete(Param,1,1);
   P:=Pos(':',Param);
   If(Pos('=',Param)>0)and((P=0)or(Pos('=',Param)<P))Then P:=Pos('=',Param);
   If P>0 Then Begin
    Key:=Copy(Param,1,P-1);
    Value:=Copy(Param,P+1,255);
   End
    Else
   Begin
    Key:=Param;
    Value:='';
   End;
    { Options courtes a la maniere de JMeter (sensibles a la casse) }
   If Dash and(Key='n')Then Begin End Else
   If Dash and(Key='t')Then PlanArg:=NextValue Else
   If Dash and(Key='l')Then JtlName:=NextValue Else
   If Dash and(Key='j')Then LogName:=NextValue Else
   If Dash and(Key='e')Then WantHtml:=True Else
   If Dash and(Key='o')Then HtmlName:=NextValue Else
   If Dash and(Key='g')Then ReportArg:=NextValue Else
   If Dash and(Copy(Key,1,1)='J')and(Length(Key)>1)Then
    AddItem(VarOverrides,0,Copy(Key,2,255),Value,'','',0)
    Else
   Begin
    Key:=UpStr(Key);
    If(Key='PLAN')or(Key='TESTPLAN')Then PlanArg:=NextValue Else
    If Key='URL'Then AddItem(QTargets,1,NextValue,'','','',0) Else
    If(Key='FILE')or(Key='FICHIER')Then AddItem(QTargets,2,NextValue,'','','',0) Else
    If Key='EXEC'Then AddItem(QTargets,3,NextValue,'','','',0) Else
    If(Key='PARAMS')or(Key='ARGS')Then QExecParams:=NextValue Else
    If(Key='COUNT')or(Key='LOOPS')Then Begin
     QCount:=StrToLong(NextValue,-1);
     If QCount<=0 Then Begin
      WriteLn('La valeur du compteur doit etre superieure a 0.');
      Halt(1);
     End;
     OvLoops:=QCount;
    End
     Else
    If(Key='THREADS')or(Key='USERS')Then Begin
     QThreads:=StrToLong(NextValue,1);
     If QThreads<1 Then QThreads:=1;
     OvThreads:=QThreads;
    End
     Else
    If Key='RAMPUP'Then Begin
     QRampUp:=StrToLong(NextValue,0);
     OvRampUp:=QRampUp;
    End
     Else
    If Key='DURATION'Then Begin
     QDuration:=StrToLong(NextValue,0);
     OvDuration:=QDuration;
    End
     Else
    If Key='THINK'Then QThink:=StrToLong(NextValue,0) Else
    If Key='METHOD'Then QMethod:=UpStr(Copy(NextValue,1,12)) Else
    If(Key='DATA')or(Key='BODY')Then QData:=NextValue Else
    If Key='HEADER'Then AddItem(QHeaders,ikHeader,NextValue,'','','',0) Else
    If Key='ASSERT'Then QAssert:=NextValue Else
    If Key='CONTAINS'Then QContains:=NextValue Else
    If Key='TIMEOUT'Then Begin
     QTimeout:=StrToLong(NextValue,0);
     If QTimeout>0 Then DefTimeout:=QTimeout;
    End
     Else
    If Key='PROXY'Then ParseHostPort(NextValue,ProxyHost,ProxyPort,8080) Else
    If Key='VAR'Then Begin
     SplitAt(NextValue,'=',Key,Value);
     AddItem(VarOverrides,0,Trim(Key),Value,'','',0);
    End
     Else
    If Key='NOKEEPALIVE'Then UseKeepAlive:=False Else
    If Key='SEED'Then RandSeed:=StrToLong(NextValue,0) Else
    If Key='JTL'Then JtlName:=NextValue Else
    If Key='LOG'Then LogName:=NextValue Else
    If Key='HTML'Then HtmlName:=NextValue Else
    If Key='CSV'Then CsvName:=NextValue Else
    If Key='GRAPH'Then ShowGraph:=True Else
    If Key='OPEN'Then OpenReport:=True Else
    If Key='SUMMARY'Then SummaryInterval:=StrToLong(NextValue,5) Else
    If Key='VERBOSE'Then Verbose:=True Else
    If Key='QUIET'Then Quiet:=True Else
    If Key='NOCHART'Then NoChart:=True Else
    If Key='MAXERROR'Then MaxErrPct:=StrToRealDef(NextValue,-1) Else
    If Key='MAXAVG'Then MaxAvgMs:=StrToRealDef(NextValue,-1) Else
    If Key='CHECK'Then CheckOnly:=True Else
    If Key='SAVE'Then SaveArg:=NextValue Else
    If Key='EXPORT'Then ExportArg:=NextValue Else
    If Key='SAMPLE'Then SampleArg:=NextValue Else
    If Key='REPORT'Then ReportArg:=NextValue Else
    If Key='GUI'Then Begin
     WantGui:=True;
     If Value<>''Then GuiPlan:=Value Else
     If(I<ParamCount)and Not(ParamStr(I+1)[1]in['/','-'])Then Begin
      Inc(I);
      GuiPlan:=ParamStr(I);
     End;
    End
     Else
    If(Key='MENU')or(Key='TEXT')or(Key='TEXTE')Then WantMenu:=True Else
    If Key='APDEX'Then Begin
     Value:=NextValue;
     ApdexT:=StrToLong(FieldOf(Value,',',1),500);
     ApdexF:=StrToLong(FieldOf(Value,',',2),ApdexT*3);
    End
     Else
    Begin
     WriteLn('Parametre inconnu : ',ParamStr(I));
     BadParam:=True;
    End;
   End;
  End
   Else
  {$IFDEF PMGUI}
  If(GuiPlan='')and((UpStr(Copy(Param,Length(Param)-3,4))='.PMT')or
                    (UpStr(Copy(Param,Length(Param)-3,4))='.JMX'))Then Begin
   WantGui:=True;
   GuiPlan:=Param;
  End
   Else
  {$ELSE}
  If(PlanArg='')and((UpStr(Copy(Param,Length(Param)-3,4))='.PMT')or
                    (UpStr(Copy(Param,Length(Param)-3,4))='.JMX'))Then PlanArg:=Param
   Else
  {$ENDIF}
  Begin
   WriteLn('Parametre inconnu : ',Param);
   BadParam:=True;
  End;
  Inc(I);
 End;
 If BadParam Then Begin
  WriteLn('Utilisez PMETER /? pour obtenir de l''aide.');
  Halt(1);
 End;
 If WantMenu Then Begin
  ApplyVarOverrides;
  Menu;
  Halt(0);
 End;
 {$IFDEF PMGUI}
 If WantGui Then Begin
  GuiMain(GuiPlan);
  Halt(0);
 End;
 {$ELSE}
 If WantGui Then Begin
  WriteLn('Interface graphique non disponible dans cette version : menu texte.');
  ApplyVarOverrides;
  Menu;
  Halt(0);
 End;
 {$ENDIF}
 If WantHtml and(HtmlName='')Then HtmlName:='rapport.html';
 If(HtmlName<>'')and(Pos('.',HtmlName)=0)Then Begin
  {$I-}MkDir(HtmlName);{$I+}
  If IOResult<>0 Then;
  {$IFDEF UNIX}
   HtmlName:=HtmlName+'/index.html';
  {$ELSE}
   HtmlName:=HtmlName+'\index.html';
  {$ENDIF}
 End;
 If SampleArg<>''Then Begin
  If WriteSamplePlan(SampleArg)Then WriteLn('Plan d''exemple ecrit dans ',SampleArg)
                               Else WriteLn('Impossible de creer ',SampleArg);
  If(PlanArg='')and(QTargets=NIL)and(ReportArg='')Then Halt(0);
 End;
  { Rapport a partir d'un fichier JTL existant }
 If ReportArg<>''Then Begin
  JtlName:='';
  If Not LoadJtl(ReportArg)Then Halt(1);
  ProduceOutputs;
  CheckCriteria(ExitCode_);
  Halt(ExitCode_);
 End;
  { Construction du plan }
 If PlanArg<>''Then Begin
  If Not LoadPlan(PlanArg)Then Halt(1);
 End
  Else
 If QTargets<>NIL Then Begin
  OvThreads:=0;
  OvLoops:=0;
  OvRampUp:=-1;
  OvDuration:=0;
  If(QCount<=0)and(QDuration=0)Then Begin
   If QTargets^.Kind in[2,3]Then Begin
    WriteLn('Le parametre /COUNT est requis.');
    Halt(1);
   End;
   QCount:=1;
  End;
  BuildQuickPlan;
 End
  Else
 Begin
  WriteLn('Parametre requis : /PLAN, /URL, /FILE, /EXEC ou /REPORT (PMETER /? pour l''aide).');
  Halt(1);
 End;
 ApplyVarOverrides;
 If CheckOnly Then Begin
  PrintPlan;
  WriteLn;
  If ValidatePlan=0 Then WriteLn('Le plan de test est valide.')
                    Else ExitCode_:=1;
 End;
 If SaveArg<>''Then Begin
  If SavePlanPMT(SaveArg)Then WriteLn('Plan enregistre dans ',SaveArg);
 End;
 If ExportArg<>''Then Begin
  If ExportJMX(ExportArg)Then WriteLn('Plan exporte au format JMeter dans ',ExportArg);
 End;
 If CheckOnly or(((SaveArg<>'')or(ExportArg<>''))and(JtlName='')and(HtmlName='')and Not ShowGraph)Then
  Halt(ExitCode_);
 If Not RunTest Then Halt(1);
 ProduceOutputs;
 CheckCriteria(ExitCode_);
 Halt(ExitCode_);
END.
