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
  11. Graphiques : console (texte), tableau de bord HTML/SVG, fenetre
      graphique GDI sous Windows, mode VGA 640x480 sous DOS.
  12. Generation du rapport a partir d'un fichier JTL existant
      (y compris un fichier produit par Apache JMeter).
  13. Menu interactif, assistant de test d'URL, criteres de reussite
      pour l'integration continue (/MAXERROR, /MAXAVG).

  Aucune unite autre que DOS n'est utilisee : les API natives (Winsock,
  WinInet, Kernel32, User32, GDI32, Shell32 sous Windows ; libc et
  libssl sous Unix ; BIOS/VGA sous DOS) sont declarees directement dans
  des directives de compilation conditionnelle.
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

{$IFDEF MSDOS}
 {$IFNDEF FPC}
  {$DEFINE PMVGA}
 {$ENDIF}
{$ENDIF}

Uses DOS;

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
 gbGdi=2;
 gbVga=3;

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

 TStepKind=(skHttp,skTcp,skFile,skExec,skPause,skTxBegin,skTxEnd,skDns);

 PItem=^TItem;
 TItem=Record
  Kind:Byte;
  A,B,C,D:PStr;
  N:LongInt;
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
  TxMatch:Integer;   { Index de l'element correspondant de transaction }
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
 TWndClassA=Record
  Style:LongWord;
  WndProc:Pointer;
  ClsExtra,WndExtra:LongInt;
  Instance,Icon,Cursor,Background:TWinHandle;
  MenuName,ClassName:PChar;
 End;
 TWinMsg=Record
  Wnd:TWinHandle;
  Message:LongWord;
  WParam:PtrUInt;
  LParam:PtrInt;
  Time:LongWord;
  Pt:TWinPoint;
  Priv:LongWord;
 End;
 TPaintStruct=Record
  DC:TWinHandle;
  Erase:LongBool;
  Paint:TWinRect;
  Restore,IncUpdate:LongBool;
  Reserved:Array[0..31] of Byte;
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
 Dll_gdi32='gdi32.dll';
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

 WM_DESTROY=$0002;
 WM_SIZE=$0005;
 WM_PAINT=$000F;
 WM_CLOSE=$0010;
 WM_ERASEBKGND=$0014;
 WM_KEYDOWN=$0100;
 WS_OVERLAPPEDWINDOW=$00CF0000;
 WS_VISIBLE=$10000000;
 CS_HREDRAW=$0002;
 CS_VREDRAW=$0001;
 SRCCOPY=$00CC0020;
 PS_SOLID=0;
 PS_DOT=2;
 DEFAULT_GUI_FONT=17;
 BKMODE_TRANSPARENT=1;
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
Function WinRegisterClassA(Var WC:TWndClassA):Word;stdcall;
         external Dll_user32 name 'RegisterClassA';
Function WinCreateWindowExA(ExStyle:LongWord;ClassName,Title:PChar;Style:LongWord;
         X,Y,W,H:LongInt;Parent,Menu,Inst:TWinHandle;Param:Pointer):TWinHandle;stdcall;
         external Dll_user32 name 'CreateWindowExA';
Function WinDefWindowProcA(Wnd:TWinHandle;Msg:LongWord;WP:PtrUInt;LP:PtrInt):PtrInt;stdcall;
         external Dll_user32 name 'DefWindowProcA';
Function WinGetMessageA(Var M:TWinMsg;Wnd:TWinHandle;MinF,MaxF:LongWord):LongInt;stdcall;
         external Dll_user32 name 'GetMessageA';
Function WinTranslateMessage(Var M:TWinMsg):LongBool;stdcall;
         external Dll_user32 name 'TranslateMessage';
Function WinDispatchMessageA(Var M:TWinMsg):PtrInt;stdcall;
         external Dll_user32 name 'DispatchMessageA';
Procedure WinPostQuitMessage(Code:LongInt);stdcall;external Dll_user32 name 'PostQuitMessage';
Function WinShowWindow(Wnd:TWinHandle;Cmd:LongInt):LongBool;stdcall;
         external Dll_user32 name 'ShowWindow';
Function WinUpdateWindow(Wnd:TWinHandle):LongBool;stdcall;
         external Dll_user32 name 'UpdateWindow';
Function WinBeginPaint(Wnd:TWinHandle;Var PS:TPaintStruct):TWinHandle;stdcall;
         external Dll_user32 name 'BeginPaint';
Function WinEndPaint(Wnd:TWinHandle;Var PS:TPaintStruct):LongBool;stdcall;
         external Dll_user32 name 'EndPaint';
Function WinGetClientRect(Wnd:TWinHandle;Var R:TWinRect):LongBool;stdcall;
         external Dll_user32 name 'GetClientRect';
Function WinInvalidateRect(Wnd:TWinHandle;R:Pointer;Erase:LongBool):LongBool;stdcall;
         external Dll_user32 name 'InvalidateRect';
Function WinLoadCursorA(Inst:TWinHandle;Name:PChar):TWinHandle;stdcall;
         external Dll_user32 name 'LoadCursorA';
Function WinDestroyWindow(Wnd:TWinHandle):LongBool;stdcall;
         external Dll_user32 name 'DestroyWindow';
Function WinFillRect(DC:TWinHandle;Var R:TWinRect;Brush:TWinHandle):LongInt;stdcall;
         external Dll_user32 name 'FillRect';

 { gdi32 }
Function WinCreatePen(Style,Width:LongInt;Color:LongWord):TWinHandle;stdcall;
         external Dll_gdi32 name 'CreatePen';
Function WinCreateSolidBrush(Color:LongWord):TWinHandle;stdcall;
         external Dll_gdi32 name 'CreateSolidBrush';
Function WinSelectObject(DC,Obj:TWinHandle):TWinHandle;stdcall;
         external Dll_gdi32 name 'SelectObject';
Function WinDeleteObject(Obj:TWinHandle):LongBool;stdcall;
         external Dll_gdi32 name 'DeleteObject';
Function WinMoveToEx(DC:TWinHandle;X,Y:LongInt;Old:Pointer):LongBool;stdcall;
         external Dll_gdi32 name 'MoveToEx';
Function WinLineTo(DC:TWinHandle;X,Y:LongInt):LongBool;stdcall;
         external Dll_gdi32 name 'LineTo';
Function WinTextOutA(DC:TWinHandle;X,Y:LongInt;S:PChar;Len:LongInt):LongBool;stdcall;
         external Dll_gdi32 name 'TextOutA';
Function WinSetBkMode(DC:TWinHandle;Mode:LongInt):LongInt;stdcall;
         external Dll_gdi32 name 'SetBkMode';
Function WinSetTextColor(DC:TWinHandle;Color:LongWord):LongWord;stdcall;
         external Dll_gdi32 name 'SetTextColor';
Function WinGetStockObject(I:LongInt):TWinHandle;stdcall;
         external Dll_gdi32 name 'GetStockObject';
Function WinGetTextExtentPoint32A(DC:TWinHandle;S:PChar;Len:LongInt;
         Var Size:TWinPoint):LongBool;stdcall;
         external Dll_gdi32 name 'GetTextExtentPoint32A';
Function WinCreateCompatibleDC(DC:TWinHandle):TWinHandle;stdcall;
         external Dll_gdi32 name 'CreateCompatibleDC';
Function WinCreateCompatibleBitmap(DC:TWinHandle;W,H:LongInt):TWinHandle;stdcall;
         external Dll_gdi32 name 'CreateCompatibleBitmap';
Function WinBitBlt(Dst:TWinHandle;X,Y,W,H:LongInt;Src:TWinHandle;SX,SY:LongInt;
         Rop:LongWord):LongBool;stdcall;external Dll_gdi32 name 'BitBlt';
Function WinDeleteDC(DC:TWinHandle):LongBool;stdcall;external Dll_gdi32 name 'DeleteDC';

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
 PlanLoaded:Boolean;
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
  GdiDC:TWinHandle;
  GraphWnd:TWinHandle;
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
 {$IFDEF PMVGA}
  FontSeg,FontOfs:Word;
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
 P^.Next:=NIL;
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
  I:=VarCount;
 End;
 VarAdd:=I;
End;

Procedure SetGlobalVar(Const N,Value:String);
Var
 I:Integer;
Begin
 I:=VarAdd(N);
 If I>0 Then SetPStr(VarDefs[I],Value);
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
  Else StepKindName:='?';
 End;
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
 If(Key='ASSERT_CODE')Then AddItem(G^.Asserts,akCodeIs,Value,'','','',0) Else
 If(Key='ASSERT_CONTAINS')Then AddItem(G^.Asserts,akBodyContains,Value,'','','',0) Else
 If(Key='ASSERT_NOTCONTAINS')Then AddItem(G^.Asserts,akBodyNotContains,Value,'','','',0) Else
 If(Key='ASSERT_DURATION')Then AddItem(G^.Asserts,akMaxDuration,'','','','',StrToLong(Value,0))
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
 Ok:Boolean;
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
   If(Sec='PLAN')or(Sec='TESTPLAN')Then Sec:='PLAN' Else
   If(Sec='VARIABLES')or(Sec='VARS')Then Sec:='VARS' Else
   If(Sec='THREADGROUP')or(Sec='GROUP')or(Sec='GROUPE')Then Begin
    If NewGroup('Groupe d''unites '+IStr(GroupCount+1))=0 Then Break;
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
   If(Sec='ENDTRANSACTION')or(Sec='END')or(Sec='/TRANSACTION')Then CurStep:=NewStep(skTxEnd) Else
   If(Sec='CSV')or(Sec='CSVDATASET')Then CurCsv:=NewCsv
    Else
   Begin
    WriteLn(FileName,'(',LineNo,') : section inconnue [',Sec,']');
    Inc(Warn);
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
  If Sec='VARS'Then SetGlobalVar(Key,Value) Else
  If Sec='PLAN'Then Ok:=ApplyPlanKey(Key,Value) Else
  If Sec='GROUP'Then Ok:=ApplyGroupKey(Groups[GroupCount],Key,Value) Else
  If CurCsv<>NIL Then Ok:=ApplyCsvKey(CurCsv,Key,Value) Else
  If CurStep<>NIL Then Ok:=ApplyStepKey(CurStep,Key,Value)
                  Else Ok:=False;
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
  If L^.Kind in[akBodyContains,akBodyNotContains,akBodyEquals,akBodyNotEquals,
                xkBoundary,xkJson]Then Begin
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
 G,I,Err,Depth:Integer;
 Stack:Array[1..16] of Integer;
 S:PStep;
Begin
 Err:=0;
 If GroupCount=0 Then Begin
  WriteLn('Erreur : le plan ne contient aucun groupe d''unites.');
  ValidatePlan:=1;
  Exit;
 End;
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  If Threads<1 Then Threads:=1;
  If Threads>MaxVU Then Begin
   WriteLn('Groupe "',Name,'" : nombre d''unites limite a ',MaxVU);
   Threads:=MaxVU;
  End;
  If FirstStep>LastStep Then Begin
   WriteLn('Erreur : le groupe "',Name,'" ne contient aucun echantillonneur.');
   Inc(Err);
  End;
  If(Loops<0)and(Duration<=0)Then
   WriteLn('Avertissement : le groupe "',Name,'" boucle indefiniment (Ctrl+C pour arreter).');
  Depth:=0;
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   If S^.Kind=skTxBegin Then Begin
    If Depth<16 Then Begin
     Inc(Depth);
     Stack[Depth]:=I;
    End;
   End
    Else
   If S^.Kind=skTxEnd Then Begin
    If Depth=0 Then Begin
     WriteLn('Erreur : fin de transaction sans debut dans "',Name,'".');
     Inc(Err);
    End
     Else
    Begin
     S^.TxMatch:=Stack[Depth];
     Steps[Stack[Depth]]^.TxMatch:=I;
     S^.Name:=Steps[Stack[Depth]]^.Name;
     Dec(Depth);
    End;
   End;
   If(S^.Kind in[skHttp,skTcp,skFile,skExec,skDns])and(PS(S^.Url)='')Then Begin
    WriteLn('Erreur : l''element "',S^.Name,'" (',StepKindName(S^.Kind),') n''a pas de cible.');
    Inc(Err);
   End;
   S^.NeedBody:=HasBodyAssert(S^.Asserts)or HasBodyAssert(S^.Extracts)or
                HasBodyAssert(Groups[G]^.Asserts)or(S^.Kind=skTcp);
   If(S^.Kind=skHttp)and(PS(S^.BodyFile)<>'')and(S^.BodyData=NIL)Then Begin
    If Not LoadBodyFile(S)Then Begin
     WriteLn('Erreur : impossible de lire le fichier de corps ',PS(S^.BodyFile));
     Inc(Err);
    End;
   End;
  End;
  If Depth>0 Then Begin
   WriteLn('Erreur : transaction non terminee dans "',Name,'".');
   Inc(Err);
  End;
 End;
 ValidatePlan:=Err;
End;

{ ====================================================================
  Affichage du plan de test
  ==================================================================== }

Function TimerDesc(K:Byte;D,R:LongInt):String;
Begin
 Case K of
  tkConstant:TimerDesc:='constante '+IStr(D)+' ms';
  tkUniform:TimerDesc:='aleatoire uniforme '+IStr(D)+' ms + 0..'+IStr(R)+' ms';
  tkGaussian:TimerDesc:='gaussienne '+IStr(D)+' ms, ecart '+IStr(R)+' ms';
  Else TimerDesc:='aucune';
 End;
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
 Pad:String;
Begin
 WriteLn('Plan de test : ',PlanName);
 If PlanComment<>''Then WriteLn('  ',PlanComment);
 If PlanFile<>''Then WriteLn('  Fichier : ',PlanFile);
 If BaseUrl<>''Then WriteLn('  URL par defaut : ',BaseUrl);
 If ProxyHost<>''Then WriteLn('  Mandataire : ',ProxyHost,':',ProxyPort);
 WriteLn('  Temoins : ',BoolStr(UseCookies),'  Keep-alive : ',BoolStr(UseKeepAlive),
         '  Delai : ',DefTimeout,' ms  Groupes consecutifs : ',BoolStr(SerialGroups));
 For I:=1 to VarCount do WriteLn('  Variable ${',VarNames[I],'} = ',PS(VarDefs[I]));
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
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   If S^.Kind=skTxEnd Then Dec(Indent,2);
   Pad:=PadR('',Indent);
   Case S^.Kind of
    skHttp:WriteLn(Pad,'[HTTP] ',S^.Name,' : ',S^.Method,' ',PS(S^.Url));
    skTcp:WriteLn(Pad,'[TCP] ',S^.Name,' : ',PS(S^.Url));
    skFile:WriteLn(Pad,'[FILE] ',S^.Name,' : ',PS(S^.Expect),' ',PS(S^.Url));
    skExec:WriteLn(Pad,'[EXEC] ',S^.Name,' : ',PS(S^.Url),' ',PS(S^.Params));
    skDns:WriteLn(Pad,'[DNS] ',S^.Name,' : ',PS(S^.Url));
    skPause:WriteLn(Pad,'[PAUSE] ',S^.Size,' ms');
    skTxBegin:WriteLn(Pad,'[TRANSACTION] ',S^.Name);
    skTxEnd:WriteLn(Pad,'[FIN TRANSACTION] ',S^.Name);
   End;
   If S^.Kind=skTxBegin Then Inc(Indent,2);
   If S^.Once Then WriteLn(Pad,'    (une seule fois par unite)');
   If PS(S^.Cond)<>''Then WriteLn(Pad,'    Condition : ',PS(S^.Cond));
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
End;

{ ====================================================================
  Enregistrement du plan au format PMT
  ==================================================================== }

Procedure WriteItemsPMT(Var F:Text;P:PItem);
Begin
 While P<>NIL do Begin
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
 Case K of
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

 Procedure WriteCsv(Grp:Integer);
 Begin
  C:=CsvList;
  While C<>NIL do Begin
   If C^.Group=Grp Then Begin
    WriteLn(F);
    WriteLn(F,'[CSV]');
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
 For I:=1 to VarCount do WriteLn(F,'VAR=',VarNames[I],'=',PS(VarDefs[I]));
 WriteItemsPMT(F,GlobalHeaders);
 WriteCsv(0);
 For G:=1 to GroupCount do With Groups[G]^ do Begin
  WriteLn(F);
  WriteLn(F,'[THREADGROUP]');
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
   WriteLn(F,'TIMER=',TimerKindName(TimerKind));
   WriteLn(F,'TIMERDELAY=',TimerDelay);
   WriteLn(F,'TIMERRANGE=',TimerRange);
  End;
  If Throughput>0 Then WriteLn(F,'THROUGHPUT=',RStr(Throughput,2));
  WriteItemsPMT(F,Headers);
  WriteItemsPMT(F,Asserts);
  WriteCsv(G);
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   WriteLn(F);
   WriteLn(F,'[',StepKindName(S^.Kind),']');
   If S^.Kind<>skTxEnd Then WriteLn(F,'NAME=',S^.Name);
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
   End;
   If S^.Timeout>0 Then WriteLn(F,'TIMEOUT=',S^.Timeout);
   If S^.Once Then WriteLn(F,'ONCE=true');
   If PS(S^.Cond)<>''Then WriteLn(F,'IF=',PS(S^.Cond));
   If S^.TimerKind<>tkNone Then Begin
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
 If JTargetLevel=okSampler Then AddItem(JTargetStep^.Asserts,Kind,A,'','','',N) Else
 If(JTargetLevel=okGroup)and(GroupCount>0)Then AddItem(Groups[GroupCount]^.Asserts,Kind,A,'','','',N)
  Else JWarn('assertion globale');
End;

Procedure JAddExtract(Kind:Byte;Const A,B,C,D:String;N:LongInt);
Begin
 If JTargetLevel=okSampler Then AddItem(JTargetStep^.Extracts,Kind,A,B,C,D,N)
                           Else JWarn('extracteur hors echantillonneur');
End;

Procedure JStartElement(Const Tag:String);
Var
 Ctx:Byte;
 TestName:String;
 G:Integer;
Begin
 JElem:=Tag;
 JElemSkip:=JInSkip or(XAttr('enabled')='false');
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
  If G>0 Then Groups[G]^.Loops:=1;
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
 If Tag='OnceOnlyController'Then JElemOwner:=okOnce Else
 If Tag='GenericController'Then JElemOwner:=okOther Else
 If(Tag='HeaderManager')or(Tag='CookieManager')or(Tag='ConfigTestElement')or
   (Tag='Arguments')or(Tag='CSVDataSet')or(Tag='ConstantTimer')or
   (Tag='UniformRandomTimer')or(Tag='GaussianRandomTimer')or
   (Tag='ConstantThroughputTimer')or(Tag='ResponseAssertion')or
   (Tag='DurationAssertion')or(Tag='SizeAssertion')or(Tag='BoundaryExtractor')or
   (Tag='RegexExtractor')or(Tag='JSONPostProcessor')Then Begin
  JElemOwner:=okConfig;
  If Tag='CookieManager'Then UseCookies:=True;
  If Tag='CSVDataSet'Then Begin
   JCsv:=NewCsv;
   If JTargetLevel=okPlan Then JCsv^.Group:=0;
  End;
 End
  Else
 If(Tag='ResultCollector')or(Tag='Summariser')or(Tag='BackendListener')or
   (Tag='CacheManager')or(Tag='AuthManager')or(Tag='DNSCacheManager')Then JElemOwner:=okOther
  Else
 Begin
  JWarn(Tag);
  JElemOwner:=okOther;
 End;
 If(JStep<>NIL)Then Begin
  If TestName<>''Then JStep^.Name:=Copy(TestName,1,80);
  If JInOnce Then JStep^.Once:=True;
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
 If JElem='ConfigTestElement'Then Begin
  If JDomain<>''Then BaseUrl:=JUrlOf(JProto,JDomain,JPort,'');
  If(BaseUrl<>'')and(BaseUrl[Length(BaseUrl)]='/')Then Delete(BaseUrl,Length(BaseUrl),1);
 End
  Else
 If(JElem='ConstantTimer')or(JElem='UniformRandomTimer')or(JElem='GaussianRandomTimer')Then Begin
  If JElem='ConstantTimer'Then K:=tkConstant Else
  If JElem='UniformRandomTimer'Then K:=tkUniform
                               Else K:=tkGaussian;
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
  If GroupCount>0 Then Groups[GroupCount]^.Throughput:=JThroughput;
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
 G,I,Lvl:Integer;
 S:PStep;
 P:PItem;
 C:PCsv;
 Proto,Host,Port,Path,A,B:String;

 Procedure Ln(Const T:String);
 Begin
  WriteLn(F,PadR('',Lvl*2),T);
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
  Ln(T);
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
 End;

 Procedure Timer(K:Byte;D,R:LongInt);
 Begin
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
 End;

 Procedure WriteAsserts(L:PItem);
 Var
  Q:PItem;
  Field:String;
  Typ:Integer;
 Begin
  Q:=L;
  While Q<>NIL do Begin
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
 End;

 Procedure CsvConfigs(Grp:Integer);
 Begin
  C:=CsvList;
  While C<>NIL do Begin
   If C^.Group=Grp Then Begin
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
 Ln('<?xml version="1.0" encoding="UTF-8"?>');
 Open('<jmeterTestPlan version="1.2" properties="5.0" jmeter="5.6.3">');
 Open('<hashTree>');
 Open('<TestPlan guiclass="TestPlanGui" testclass="TestPlan" testname="'+HtmlEsc(PlanName)+'">');
 SProp('TestPlan.comments',PlanComment);
 BProp('TestPlan.functional_mode',False);
 BProp('TestPlan.serialize_threadgroups',SerialGroups);
 Open('<elementProp name="TestPlan.user_defined_variables" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" testname="Variables">');
 Open('<collectionProp name="Arguments.arguments">');
 For I:=1 to VarCount do Begin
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
  Open('<hashTree>');
  HeaderMgr(Headers);
  Timer(TimerKind,TimerDelay,TimerRange);
  If Throughput>0 Then Begin
   Open('<ConstantThroughputTimer guiclass="TestBeanGUI" testclass="ConstantThroughputTimer" testname="Debit constant">');
   Ln('<intProp name="calcMode">2</intProp>');
   Open('<doubleProp>');
   Ln('<name>throughput</name>');
   Ln('<value>'+RStr(Throughput,1)+'</value>');
   Ln('<savedValue>0.0</savedValue>');
   Close_('</doubleProp>');
   Close_('</ConstantThroughputTimer>');
   Ln('<hashTree/>');
  End;
  WriteAsserts(Asserts);
  CsvConfigs(G);
  For I:=FirstStep to LastStep do Begin
   S:=Steps[I];
   Case S^.Kind of
    skTxBegin:Begin
     Open('<TransactionController guiclass="TransactionControllerGui" testclass="TransactionController" testname="'+
          HtmlEsc(S^.Name)+'">');
     BProp('TransactionController.includeTimers',False);
     Close_('</TransactionController>');
     Open('<hashTree>');
     Continue;
    End;
    skTxEnd:Begin
     Close_('</hashTree>');
     Continue;
    End;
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
   Open('<hashTree>');
   HeaderMgr(S^.Headers);
   Timer(S^.TimerKind,S^.TimerDelay,S^.TimerRange);
   WriteAsserts(S^.Asserts);
   WriteAsserts(S^.Extracts);
   Close_('</hashTree>');
  End;
  Close_('</hashTree>');
 End;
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
  If StartsWith(UpStr(Trim(PS(L^.A))),U)Then Begin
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
  ReqAdd(V,Subst(V,PS(L^.A)));
  ReqAdd(V,#13#10);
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
 If(S^.Think>0)and(V^.State=vsReady)and Not V^.StopNow Then Begin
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
  If(C^.Group=0)or(C^.Group=V^.Group)Then Begin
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
 S:PStep;
 G:PGroup;
 D:Real;
 Guard:Integer;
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
  If S^.Kind=skTxEnd Then Begin
   CloseTransaction(V);
   Inc(V^.StepIdx);
   Continue;
  End;
  If(S^.Once and(V^.Iter>1))or((PS(S^.Cond)<>'')and Not EvalCond(V,PS(S^.Cond)))Then Begin
   If(S^.Kind=skTxBegin)and(S^.TxMatch>0)Then V^.StepIdx:=S^.TxMatch+1
                                         Else Inc(V^.StepIdx);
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
  If(Kind in[skHttp,skTcp,skFile,skExec,skDns,skTxBegin])and(Pos('${',Name)=0)Then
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
  For T:=1 to Threads do Begin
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
   Prev:=Groups[G-1]^.Activated and(Groups[G-1]^.Finished>=Groups[G-1]^.Threads);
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
 Until False;
 TestEndMs:=NowMs;
 EndDateStr:=DateTimeStr;
 RemoveStopHandler;
 SummaryTick(True);
 FreeVUs;
 CloseOutputs;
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
 For I:=1 to LabelCount do PrintStatRow(Labels[I],I);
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
 For I:=1 to LabelCount do Row(Labels[I],I);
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
  Primitives graphiques (texte, SVG, GDI, VGA)
  ------------------------------------------------------------------- }

{$IFDEF WINDOWS}
Function ColorRef(C:Byte):LongWord;
Var
 H:String;
Begin
 H:=RGBHex[C];
 ColorRef:=LongWord(HexVal(H[2])*16+HexVal(H[3]))or
           (LongWord(HexVal(H[4])*16+HexVal(H[5]))shl 8)or
           (LongWord(HexVal(H[6])*16+HexVal(H[7]))shl 16);
End;
{$ENDIF}

{$IFDEF PMVGA}
Procedure VgaPixel(X,Y:Integer;C:Byte);
Var
 Ofs:Word;
 Dummy:Byte;
Begin
 If(X<0)or(X>639)or(Y<0)or(Y>479)Then Exit;
 Ofs:=Y*80+(X shr 3);
 Port[$3CE]:=0;
 Port[$3CF]:=C;
 Port[$3CE]:=1;
 Port[$3CF]:=$0F;
 Port[$3CE]:=8;
 Port[$3CF]:=$80 shr(X and 7);
 Dummy:=Mem[$A000:Ofs];
 Mem[$A000:Ofs]:=$FF;
End;

Procedure VgaClear(C:Byte);
Var
 I:Word;
 Dummy:Byte;
Begin
 Port[$3CE]:=0;
 Port[$3CF]:=C;
 Port[$3CE]:=1;
 Port[$3CF]:=$0F;
 Port[$3CE]:=8;
 Port[$3CF]:=$FF;
 For I:=0 to 38399 do Begin
  Dummy:=Mem[$A000:I];
  Mem[$A000:I]:=$FF;
 End;
End;

Procedure VgaChar(X,Y:Integer;Ch:Char;C:Byte);
Var
 Row,Col:Integer;
 Bits:Byte;
Begin
 For Row:=0 to 15 do Begin
  Bits:=Mem[FontSeg:FontOfs+Ord(Ch)*16+Row];
  For Col:=0 to 7 do If(Bits and($80 shr Col))<>0 Then VgaPixel(X+Col,Y+Row,C);
 End;
End;
{$ENDIF}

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
 {$IFDEF WINDOWS}
 Pen,Old:TWinHandle;
 W:LongInt;
 {$ENDIF}
Begin
 Case GrBackend of
  gbSvg:Begin
   Write(SvgOut^,'<line x1="',X1,'" y1="',Y1,'" x2="',X2,'" y2="',Y2,'" stroke="',RGBHex[C],'"');
   If C in[clGrid]Then Write(SvgOut^,' stroke-dasharray="3,3"');
   If Not(C in[clGrid,clAxis,clBlack])Then Write(SvgOut^,' stroke-width="2"');
   WriteLn(SvgOut^,'/>');
  End;
  {$IFDEF WINDOWS}
  gbGdi:Begin
   If C in[clGrid,clAxis,clBlack]Then W:=1
                                 Else W:=2;
   Pen:=WinCreatePen(PS_SOLID,W,ColorRef(C));
   Old:=WinSelectObject(GdiDC,Pen);
   WinMoveToEx(GdiDC,X1,Y1,NIL);
   WinLineTo(GdiDC,X2,Y2);
   WinSelectObject(GdiDC,Old);
   WinDeleteObject(Pen);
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
    If GrBackend=gbText Then TextPlot(X1,Y1,Ch)
    {$IFDEF PMVGA}
     Else VgaPixel(X1,Y1,C)
    {$ENDIF};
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
 {$IFDEF WINDOWS}
 R:TWinRect;
 Br:TWinHandle;
 {$ENDIF}
Begin
 If X2<X1 Then Begin X:=X1; X1:=X2; X2:=X; End;
 If Y2<Y1 Then Begin Y:=Y1; Y1:=Y2; Y2:=Y; End;
 Case GrBackend of
  gbSvg:WriteLn(SvgOut^,'<rect x="',X1,'" y="',Y1,'" width="',X2-X1+1,'" height="',Y2-Y1+1,
                '" fill="',RGBHex[C],'"/>');
  {$IFDEF WINDOWS}
  gbGdi:Begin
   R.Left:=X1;
   R.Top:=Y1;
   R.Right:=X2+1;
   R.Bottom:=Y2+1;
   Br:=WinCreateSolidBrush(ColorRef(C));
   WinFillRect(GdiDC,R,Br);
   WinDeleteObject(Br);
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
  {$IFDEF PMVGA}
  gbVga:For Y:=Y1 to Y2 do For X:=X1 to X2 do VgaPixel(X,Y,C);
  {$ENDIF}
 End;
End;

Function GrTextW(Const S:String):LongInt;
{$IFDEF WINDOWS}
Var
 Z:Array[0..255] of Char;
 Sz:TWinPoint;
 I:Integer;
{$ENDIF}
Begin
 {$IFDEF WINDOWS}
 If GrBackend=gbGdi Then Begin
  For I:=1 to Length(S)do Z[I-1]:=S[I];
  Z[Length(S)]:=#0;
  If WinGetTextExtentPoint32A(GdiDC,@Z,Length(S),Sz)Then GrTextW:=Sz.X
                                                   Else GrTextW:=Length(S)*GrCW;
  Exit;
 End;
 {$ENDIF}
 GrTextW:=Length(S)*GrCW;
End;

 { Align : 0 = gauche, 1 = centre, 2 = droite ; Y = haut du texte }
Procedure GrText(X,Y:LongInt;Const S:String;C:Byte;Align:Byte);
Var
 W,I:LongInt;
 {$IFDEF WINDOWS}
 Z:Array[0..255] of Char;
 {$ENDIF}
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
  {$IFDEF WINDOWS}
  gbGdi:Begin
   For I:=1 to Length(S)do Z[I-1]:=S[I];
   Z[Length(S)]:=#0;
   WinSetBkMode(GdiDC,BKMODE_TRANSPARENT);
   WinSetTextColor(GdiDC,ColorRef(C));
   WinTextOutA(GdiDC,X,Y,@Z,Length(S));
  End;
  {$ENDIF}
  gbText:For I:=1 to Length(S)do TextPlot(X+I-1,Y,S[I]);
  {$IFDEF PMVGA}
  gbVga:For I:=1 to Length(S)do VgaChar(X+(I-1)*8,Y,S[I],C);
  {$ENDIF}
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
 GrText(X+W div 2,Y+1,ChTitle+' ('+ChYUnit+')',clBlack,1);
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
 For I:=1 to LabelCount do ApdexRow(I,Labels[I].Name);
 WriteLn(F,'</table>');
  { Statistiques }
 WriteLn(F,'<h2>Statistiques</h2><table>');
 WriteLn(F,'<tr><th class="l">&Eacute;tiquette</th><th>&Eacute;chant.</th><th>KO</th><th>Erreur %</th>',
         '<th>Moyenne</th><th>Min</th><th>Max</th><th>M&eacute;diane</th><th>90e</th><th>95e</th>',
         '<th>99e</th><th>Trans./s</th><th>Re&ccedil;u Ko/s</th><th>Envoy&eacute; Ko/s</th></tr>');
 StatRow(Total,0,True);
 For I:=1 to LabelCount do StatRow(Labels[I],I,False);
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

{ -------------------------------------------------------------------
  Fenetre graphique (Windows GDI) et mode VGA (DOS)
  ------------------------------------------------------------------- }

{$IFDEF WINDOWS}
Procedure PaintGraphs(Wnd:TWinHandle);
Var
 PS_:TPaintStruct;
 DC,MemDC,Bmp,OldBmp,OldFont:TWinHandle;
 R:TWinRect;
 W,H,CW,CH,Col,Row,M,HeadH:LongInt;
 Sz:TWinPoint;
 Kind:Byte;
 S:String;
Begin
 DC:=WinBeginPaint(Wnd,PS_);
 WinGetClientRect(Wnd,R);
 W:=R.Right-R.Left;
 H:=R.Bottom-R.Top;
 If(W>50)and(H>50)Then Begin
  MemDC:=WinCreateCompatibleDC(DC);
  Bmp:=WinCreateCompatibleBitmap(DC,W,H);
  OldBmp:=WinSelectObject(MemDC,Bmp);
  OldFont:=WinSelectObject(MemDC,WinGetStockObject(DEFAULT_GUI_FONT));
  GdiDC:=MemDC;
  GrBackend:=gbGdi;
  If WinGetTextExtentPoint32A(MemDC,'X',1,Sz)Then Begin
   GrCW:=Sz.X;
   GrCH:=Sz.Y;
  End
   Else
  Begin
   GrCW:=7;
   GrCH:=14;
  End;
  GrFill(0,0,W-1,H-1,7);
  HeadH:=GrCH*3+8;
  GrFill(0,0,W-1,HeadH-1,1);
  GrText(12,4,'PMETER - '+PlanName,clWhite,0);
  S:=IStr(Total.Count)+' echantillons   Erreurs '+RStr(StatErrPct(Total),2)+'%   Moyenne '+
     RStr(StatAvg(Total),0)+' ms   Debit '+RStr(StatRate(Total),2)+'/s   APDEX '+RStr(Apdex(0),3)+
     '   (Echap pour fermer)';
  GrText(12,4+GrCH+4,S,clWhite,0);
  M:=8;
  CW:=(W-M*4)div 3;
  CH:=(H-HeadH-M*3)div 2;
  For Kind:=1 to gkLast do Begin
   Col:=(Kind-1)mod 3;
   Row:=(Kind-1)div 3;
   PrepChart(Kind,MaxL(CW div 6,10),True);
   DrawChart(M+Col*(CW+M),HeadH+M+Row*(CH+M),CW,CH);
  End;
  WinBitBlt(DC,0,0,W,H,MemDC,0,0,SRCCOPY);
  WinSelectObject(MemDC,OldFont);
  WinSelectObject(MemDC,OldBmp);
  WinDeleteObject(Bmp);
  WinDeleteDC(MemDC);
 End;
 WinEndPaint(Wnd,PS_);
End;

Function GraphWndProc(Wnd:TWinHandle;Msg:LongWord;WP:PtrUInt;LP:PtrInt):PtrInt;stdcall;
Begin
 GraphWndProc:=0;
 Case Msg of
  WM_PAINT:PaintGraphs(Wnd);
  WM_ERASEBKGND:GraphWndProc:=1;
  WM_SIZE:WinInvalidateRect(Wnd,NIL,False);
  WM_KEYDOWN:If WP=27 Then WinDestroyWindow(Wnd);
  WM_DESTROY:WinPostQuitMessage(0);
  Else GraphWndProc:=WinDefWindowProcA(Wnd,Msg,WP,LP);
 End;
End;

Procedure ShowGraphWindow;
Var
 WC:TWndClassA;
 M:TWinMsg;
 Inst:TWinHandle;
Begin
 Inst:=WinGetModuleHandleA(NIL);
 FillChar(WC,SizeOf(WC),0);
 WC.Style:=CS_HREDRAW or CS_VREDRAW;
 WC.WndProc:=@GraphWndProc;
 WC.Instance:=Inst;
 WC.Cursor:=WinLoadCursorA(0,PChar(PtrUInt(32512)));
 WC.ClassName:='PMETERGRAPH';
 WinRegisterClassA(WC);
 GraphWnd:=WinCreateWindowExA(0,'PMETERGRAPH','PMETER - Graphiques du test de charge',
                              WS_OVERLAPPEDWINDOW or WS_VISIBLE,40,30,1280,820,0,0,Inst,NIL);
 If GraphWnd=0 Then Begin
  WriteLn('Impossible de creer la fenetre graphique.');
  Exit;
 End;
 WinShowWindow(GraphWnd,SW_SHOWNORMAL);
 WinUpdateWindow(GraphWnd);
 While WinGetMessageA(M,0,0,0)>0 do Begin
  WinTranslateMessage(M);
  WinDispatchMessageA(M);
 End;
End;
{$ENDIF}

{$IFDEF PMVGA}
Procedure ShowGraphVga;
Var
 R:Registers;
 Kind:Byte;
 K:Word;
Begin
 R.AX:=$0012;
 Intr($10,R);
 R.AX:=$1130;
 R.BH:=6;
 Intr($10,R);
 FontSeg:=R.ES;
 FontOfs:=R.BP;
 GrBackend:=gbVga;
 GrCW:=8;
 GrCH:=16;
 Kind:=1;
 While Kind<=gkLast do Begin
  VgaClear(clWhite);
  GrFill(0,0,639,19,1);
  GrText(4,2,'PMETER - graphique '+IStr(Kind)+'/'+IStr(gkLast)+
         ' (touche : suivant, Echap : quitter)',clWhite,0);
  PrepChart(Kind,70,True);
  DrawChart(0,22,640,458);
  K:=DosReadKey;
  If Lo(K)=27 Then Break;
  Inc(Kind);
 End;
 R.AX:=$0003;
 Intr($10,R);
End;
{$ENDIF}

Procedure ShowGraphs;
Begin
 If Not HaveResults or(SampleCount=0)Then Begin
  WriteLn('Aucun resultat a afficher.');
  Exit;
 End;
 {$IFDEF WINDOWS}
  ShowGraphWindow;
 {$ELSE}
  {$IFDEF PMVGA}
   ShowGraphVga;
  {$ELSE}
   PrintConsoleCharts;
   PrintTextChart(gkThreads);
   PrintTextChart(gkBytes);
  {$ENDIF}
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
 WriteLn('          PMETER                    (menu interactif)');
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

{ -------------------------------------------------------------------
  Programme principal
  ------------------------------------------------------------------- }

Var
 I,ExitCode_:Integer;
 Param,Key,Value,PlanArg,ReportArg,SaveArg,ExportArg,SampleArg:String;
 CheckOnly,WantHtml,BadParam,Dash:Boolean;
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
 ExitCode_:=0;
 If ParamCount=0 Then Begin
  Menu;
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
