{ @author: Sylvain Maltais (support@gladir.com)
  @created: 2022
  @website(https://www.gladir.com/dev-cools)
  @abstract(Target: Turbo Pascal, Free Pascal)
}

Program PMETER;

{$M 16384,0,65536}
{$IFDEF FPC}{$MODE TP}{$ENDIF}

Uses
 {$IFDEF FPC}
  Crt, PtcGraph, PtcCrt, PtcMouse, Dos
 {$ELSE}
  Crt, Graph, Dos
 {$ENDIF};

Var
 StartTime:LongInt;
 LogFile:Text;
 ModeTest:(_None,_TestFile,_TestExec);
 Count,I:Integer;
 Err:Word;
 LogName,FileName,ExecName:String;

Function StrToUpper(S:String):String;
Var
 I:Byte;
Begin
 For I:=1 to Length(S)do Begin
  If S[I] in['a'..'z']Then S[I]:=Chr(Ord(S[I])-32);
 End;
 StrToUpper:=S;
End;

Function GetCurrTime:LongInt;
Var
 Hour,Min,Sec,Sec100:Word;
Begin
 GetTime(Hour,Min,Sec,Sec100);
 GetCurrTime:=Sec100+(Sec*100)+(Min*60*100)+(Hour*60*60*100);
End;

Procedure TestExec;
Var J: Integer; ErrorCode, ExitCode: Word;
Begin
 For J:=1 To Count Do Begin
  SwapVectors; Exec(ExecName,''); SwapVectors;
  ErrorCode:=DosError; ExitCode:=DosExitCode;
  If LogName<>'' Then Begin
   WriteLn(LogFile,GetCurrTime-StartTime,' : Execution de ',ExecName);
   WriteLn(LogFile,'Code de sortie : ',ExitCode,', erreur : ',ErrorCode);
  End;
  If ErrorCode<>0 Then WriteLn('Erreur d''execution : ',ErrorCode);
 End;
End;

Procedure TestOpenFiles;
Var FileToOpen: File; J: Integer; ErrorCode: Word;
Begin
 For J:=1 To Count Do Begin
  Assign(FileToOpen,FileName);
  {$I-} Reset(FileToOpen,1); ErrorCode:=IOResult; {$I+}
  If ErrorCode=0 Then Begin
   {$I-} Close(FileToOpen); ErrorCode:=IOResult; {$I+}
  End;
  If LogName<>'' Then Begin
   WriteLn(LogFile,GetCurrTime-StartTime,' : Ouverture de ',FileName);
   WriteLn(LogFile,'Resultat de l''ouverture : ',ErrorCode);
  End;
  If ErrorCode<>0 Then WriteLn('Erreur d''ouverture : ',ErrorCode);
 End;
End;

Procedure RunCLI;
BEGIN
 Assign(Output,''); Rewrite(Output);
 If(ParamStr(1)='/?')or(ParamStr(1)='--help')or(ParamStr(1)='-h')Then Begin
  WriteLn('PMETER : Cette commande permet de faire des tests de charge.');
  WriteLn;
  WriteLn('Sans argument : interface graphique et edition des plans de test.');
  WriteLn('Syntaxe : PMETER /FILE:nomdufichier /COUNT:nombre [/LOG:nomdufichier]');
  WriteLn('          PMETER /EXEC:nomdufichier /COUNT:nombre [/LOG:nomdufichier]');
  WriteLn;
  WriteLn(' /COUNT:nombre       Ce parametre permet d''indiquer le nombre de r‚p‚tition');
  WriteLn(' /EXEC:nomdufichier  Ce parametre permet d''indiquer le fichier ex‚cutable');
  WriteLn(' /FILE:nomdufichier  Ce parametre permet d''indiquer le fichier … ouvrir');
  WriteLn(' /LOG:nomdufichier   Ce parametre permet d''indiquer le fichier ',
                                'recevant les r‚sultats');
 End
  Else
 If ParamCount>0Then Begin
  ModeTest:=_None;
  FileName:='';
  ExecName:='';
  LogName:='';
  Count:=1;
  For I:=1 to ParamCount do Begin
   If Copy(StrToUpper(ParamStr(I)),1,7)='/COUNT:'Then Begin
    Val(Copy(ParamStr(I),8,255),Count,Err);
    If Err>0Then Begin
     WriteLn('Valeur de compteur invalide');
     Halt;
    End;
    If Count<=0Then Begin
     WriteLn('La valeur du compteur doit ˆtre sup‚rieur … 0.');
     Halt;
    End;
   End
    Else
   If Copy(StrToUpper(ParamStr(I)),1,6)='/EXEC:'Then Begin
    ModeTest:=_TestExec;
    ExecName:=Copy(ParamStr(I),7,255);
   End
    Else
   If Copy(StrToUpper(ParamStr(I)),1,6)='/FILE:'Then Begin
    ModeTest:=_TestFile;
    FileName:=Copy(ParamStr(I),7,255);
   End
    Else
   If Copy(StrToUpper(ParamStr(I)),1,5)='/LOG:'Then Begin
    LogName:=Copy(ParamStr(I),6,255);
   End
    Else
   Begin
    WriteLn('ParamŠtre inconnu');
    Halt;
   End;
  End;
  If LogName<>''Then Begin
   Assign(LogFile,LogName);
   {$I-}Rewrite(LogFile); {$I+}
   If IoResult<>0Then Begin
    WriteLn('Impossible de cr‚er le fichier de journal des op‚rations !');
    Halt;
   End;
  End;
  StartTime:=GetCurrTime;
  Case ModeTest of
   _None:WriteLn('Mode de test non-d‚fini');
   _TestFile:TestOpenFiles;
   _TestExec:TestExec;
  End;
  If LogName<>''Then Close(LogFile);
 End
  Else
 WriteLn('ParamŠtre requis');
END;

{ Interface autonome : aucun fichier inclus, aucune unite supplementaire. }
Const
 MAX_NODES = 48;
 MAX_RESULTS = 200;
 PLAN_MAGIC = 'PMETER PLAN 1';
Type
 TNode = Record
  Kind, Parent: Integer; { 0 = plan, 1 = groupe, 2 = fichier, 3 = programme }
  Name: String[64];
  Target: String[180];
  Args: String[120];
  Loops, PauseMS: Integer;
  Enabled: Boolean;
 End;
 TResult = Record
  Name: String[64];
  Duration: LongInt;
  Code: Word;
 End;
Var
 Nodes, DraftNodes: Array[0..MAX_NODES-1] Of TNode;
 Results: Array[1..MAX_RESULTS] Of TResult;
 NodeCount, Selected, TreeTop, ResultCount, ResultTop: Integer;
 SW, SH, SplitX, FocusField, OpenMenu, HoverMenu, HoverItem: Integer;
 MenuX: Array[0..5] Of Integer;
 MenuTitles: Array[0..5] Of String[12];
 PlanPath, StatusText: String;
 Changed, AppDone, StopRun: Boolean;
 TotalSamples, FailedSamples, TotalTime: LongInt;
 GDriver, GMode, PrevMouse, LastHover: Integer;

Function NStr(N: LongInt): String;
Var S: String;
Begin Str(N,S); NStr:=S; End;

Procedure MouseRead(Var X,Y,B: Integer);
{$IFDEF FPC}
Var LX,LY,LB: LongInt;
Begin
 PtcMouse.GetMouseState(LX,LY,LB); X:=LX; Y:=LY; B:=LB;
End;
{$ELSE}
Var R: Registers;
Begin R.AX:=3; Intr($33,R); X:=R.CX; Y:=R.DX; B:=R.BX; End;
{$ENDIF}

Procedure MouseHide;
{$IFDEF FPC}
Begin PtcMouse.HideMouse; End;
{$ELSE}
Var R: Registers;
Begin R.AX:=2; Intr($33,R); End;
{$ENDIF}

Procedure MouseShow;
{$IFDEF FPC}
Begin PtcMouse.ShowMouse; End;
{$ELSE}
Var R: Registers;
Begin R.AX:=1; Intr($33,R); End;
{$ENDIF}

Procedure MouseInit;
{$IFDEF FPC}
Begin PtcMouse.InitMouse; End;
{$ELSE}
Var R: Registers;
Begin R.AX:=0; Intr($33,R); End;
{$ENDIF}

Procedure Box(X,Y,W,H,C: Integer);
Begin SetFillStyle(SolidFill,C); Bar(X,Y,X+W-1,Y+H-1); End;

Procedure Txt(X,Y,C: Integer; S: String);
Begin SetColor(C); OutTextXY(X,Y,S); End;

Function Fit(S: String; Width: Integer): String;
Var N: Integer;
Begin
 N:=Width Div 8; If N<0 Then N:=0;
 If Length(S)>N Then Begin
  If N>3 Then S:=Copy(S,1,N-3)+'...' Else S:=Copy(S,1,N);
 End;
 Fit:=S;
End;

Procedure Button(X,Y,W: Integer; S: String);
Begin
 Box(X,Y,W,24,LightGray); SetColor(White);
 Line(X,Y,X+W-1,Y); Line(X,Y,X,Y+23);
 SetColor(DarkGray); Line(X,Y+23,X+W-1,Y+23);
 Line(X+W-1,Y,X+W-1,Y+23);
 Txt(X+6,Y+8,Black,Fit(S,W-12));
End;

Procedure DrawUI; Forward;
Procedure Action(Cmd: Integer); Forward;

Function Prompt(Title, LabelText: String; Var Value: String): Boolean;
Var X,Y,W,MX,MY,B,PB: Integer; K: Char; S,VisibleText: String; Fresh,Done,OK: Boolean;
Begin
 W:=SW-80; If W>560 Then W:=560;
 X:=(SW-W) Div 2; Y:=(SH-132) Div 2;
 S:=Value; Fresh:=True; Done:=False; OK:=False;
 MouseRead(MX,MY,PB);
 Repeat
  MouseHide;
  Box(X,Y,W,132,LightGray); SetColor(Black); Rectangle(X,Y,X+W,Y+132);
  Box(X+1,Y+1,W-1,20,Blue); Txt(X+8,Y+6,White,Title);
  Txt(X+12,Y+34,Black,Fit(LabelText,W-24));
  Box(X+12,Y+52,W-24,24,White);
  SetColor(DarkGray); Rectangle(X+12,Y+52,X+W-12,Y+76);
  VisibleText:=S;
  While Length(VisibleText)>(W-48) Div 8 Do Delete(VisibleText,1,1);
  Txt(X+18,Y+60,Black,VisibleText+'_');
  Button(X+W-184,Y+94,76,'OK'); Button(X+W-98,Y+94,86,'Annuler');
  MouseShow;
  Repeat
   MouseRead(MX,MY,B);
   If KeyPressed Then Break;
   If ((B And 1)<>0) And ((PB And 1)=0) Then Break;
   PB:=B; Delay(10);
  Until False;
  If KeyPressed Then Begin
   K:=ReadKey;
   If K=#0 Then ReadKey
   Else If K=#27 Then Done:=True
   Else If K=#13 Then Begin OK:=True; Done:=True; End
   Else If K=#8 Then Begin
    If Fresh Then S:='' Else Delete(S,Length(S),1); Fresh:=False;
   End Else If K>=#32 Then Begin
    If Fresh Then S:=''; Fresh:=False;
    If Length(S)<180 Then S:=S+K;
   End;
  End;
  If ((B And 1)<>0) And ((PB And 1)=0) And
     (MY>=Y+94) And (MY<=Y+118) Then Begin
   If (MX>=X+W-184) And (MX<X+W-108) Then Begin OK:=True; Done:=True; End;
   If (MX>=X+W-98) And (MX<X+W-12) Then Done:=True;
  End;
  PB:=B;
 Until Done;
 If OK Then Value:=S;
 Repeat MouseRead(MX,MY,B); Delay(5); Until (B And 1)=0;
 PrevMouse:=0; Prompt:=OK; DrawUI;
End;

{ Illustration vectorielle BGI, sans ressource ni unite supplementaire. }
Procedure DrawAboutRace(CX, Y: Integer);
Var J,PC,LastPX,LastPY: Integer;
    Shape: Array[1..100] Of PointType;

 Procedure Oval(X,CY,RX,RY,C: Integer);
 Begin SetColor(C); SetFillStyle(SolidFill,C); FillEllipse(X,CY,RX,RY); End;

 Procedure Stroke(X1,Y1,X2,Y2,C: Integer);
 Begin SetColor(C); Line(CX+X1,Y+Y1,CX+X2,Y+Y2); End;

 { Coordinates follow the supplied side-profile SVG, reduced to BGI pixels. }
 Function CarX(A: Integer): Integer;
 Begin CarX:=CX-260+LongInt(A)*29 Div 100; End;

 Function CarY(A: Integer): Integer;
 Begin CarY:=Y+40+LongInt(A)*29 Div 100; End;

 Procedure P(A,B: Integer);
 Begin
  If PC<100 Then Begin
   Inc(PC); Shape[PC].X:=CarX(A); Shape[PC].Y:=CarY(B);
  End;
  LastPX:=A; LastPY:=B;
 End;

 Procedure Q(AX,AY,BX,BY: Integer);
 Var T,SX,SY: Integer; PX,PY: LongInt;
 Begin
  SX:=LastPX; SY:=LastPY;
  For T:=1 To 8 Do Begin
   PX:=LongInt(8-T)*(8-T)*SX+LongInt(2*T)*(8-T)*AX+LongInt(T)*T*BX;
   PY:=LongInt(8-T)*(8-T)*SY+LongInt(2*T)*(8-T)*AY+LongInt(T)*T*BY;
   P(PX Div 64,PY Div 64);
  End;
 End;

 Procedure Paint(C: Integer);
 Begin SetColor(Black); SetFillStyle(SolidFill,C); FillPoly(PC,Shape); PC:=0; End;

 Procedure CarLine(X1,Y1,X2,Y2,C: Integer);
 Begin SetColor(C); Line(CarX(X1),CarY(Y1),CarX(X2),CarY(Y2)); End;

 Procedure Wheel(AX,AY,R: Integer);
 Var WX,WY,Rad,K,DX,DY: Integer;
 Begin
  WX:=CarX(AX); WY:=CarY(AY); Rad:=R*29 Div 100;
  Oval(WX,WY,Rad,Rad,Black);
  SetColor(DarkGray); Circle(WX,WY,Rad-2);
  SetColor(Yellow); Arc(WX,WY,35,300,Rad-4);
  Oval(WX,WY,Rad-8,Rad-8,DarkGray);
  SetColor(LightGray); Circle(WX,WY,Rad-8);
  For K:=0 To 7 Do Begin
   DX:=Round(Cos(K*Pi/4)*(Rad-9)); DY:=Round(Sin(K*Pi/4)*(Rad-9));
   Line(WX,WY,WX+DX,WY+DY);
  End;
  Oval(WX,WY,4,4,Black); Oval(WX,WY,2,2,LightGray);
  SetColor(LightGray); Arc(WX,WY,65,145,Rad-1);
 End;

Begin
 { Track and sky. The observer stands behind the track edge. }
 Box(CX-264,Y,528,154,LightCyan);
 Box(CX-264,Y+93,528,15,Green);
 Box(CX-264,Y+108,528,46,DarkGray);
 For J:=0 To 10 Do Box(CX-258+J*48,Y+139,26,3,White);
 For J:=0 To 25 Do
  If Odd(J) Then Box(CX-264+J*20,Y+105,20,5,White)
  Else Box(CX-264+J*20,Y+105,20,5,Red);
 { Speed streaks behind the car, which travels to the right. }
 Stroke(-254,75,-210,75,White); Stroke(-247,86,-199,86,White);
 Stroke(-257,98,-217,98,White);
 { Low floor and independent rear wing; no wheel arches. }
 PC:=0; P(112,240); P(226,225); P(651,225); P(748,244);
 P(907,252); P(907,263); P(125,260); Paint(Black);
 P(77,83); P(205,83); P(192,100); P(78,100); Paint(DarkGray);
 P(145,112); P(160,112); P(177,224); P(160,224); Paint(Black);
 P(72,69); P(94,69); P(94,149); P(72,149); Paint(Red);
 CarLine(94,75,200,75,White); CarLine(96,108,184,108,DarkGray);
 { Smooth engine cover, sidepods and long tapered nose. }
 P(125,229); Q(185,194,270,174); P(318,116); Q(342,94,382,99);
 Q(404,101,417,110); P(453,151); P(477,157); P(505,184);
 Q(548,186,575,188); Q(614,198,642,206); P(722,211);
 Q(780,224,816,231); P(914,239); Q(924,242,924,250);
 Q(871,256,804,253); P(680,241); P(564,239); P(493,253);
 P(264,253); Q(187,249,125,229); Paint(Red);
 P(350,101); Q(370,91,392,103); P(401,113); P(350,113); Paint(Black);
 P(270,194); Q(344,177,421,182); P(477,193); Q(464,212,451,231);
 P(291,231); Q(277,219,270,194); Paint(Red);
 CarLine(290,233,449,233,Brown);
 P(438,184); P(479,192); P(467,205); P(435,201); Paint(Black);
 P(245,216); Q(320,199,365,197); P(418,197);
 P(363,207); P(260,228); Paint(White);
 CarLine(287,165,324,121,LightRed); CarLine(324,121,345,112,LightRed);
 { Recessed cockpit, helmet, visor and curved halo safety bar. }
 P(418,151); Q(450,146,477,157); P(505,184); P(460,184); P(436,170); Paint(Black);
 P(442,156); Q(434,134,450,126); Q(474,115,484,138);
 P(482,158); Paint(Yellow);
 P(460,135); P(483,133); P(484,144); P(461,147); Paint(Black);
 P(424,166); P(432,145); Q(455,139,486,147); P(511,185);
 P(504,185); P(482,154); Q(455,146,438,151); P(431,168); Paint(DarkGray);
 { Exposed suspension arms join the chassis to each wheel hub. }
 CarLine(282,203,229,248,Black); CarLine(314,234,229,248,LightGray);
 CarLine(661,218,794,260,Black); CarLine(687,245,794,224,Black);
 CarLine(661,220,794,262,DarkGray);
 { Multi-element front wing and vertical endplate. }
 P(834,257); P(932,247); P(952,254); P(946,270); P(831,270); Paint(Black);
 P(849,251); P(919,244); P(919,252); P(849,261); Paint(Red);
 CarLine(837,265,937,257,LightGray);
 P(922,225); P(942,225); P(942,270); P(922,270); Paint(Red);
 CarLine(926,231,938,231,White);
 Txt(CarX(367),CarY(211),White,'01');
 { Foreground wheels are drawn LAST, outside the bodywork. }
 Wheel(229,248,73); Wheel(794,260,61);
 { Observer in profile: cap, eye and nose face the passing car. }
 Oval(CX+218,Y+43,16,21,Brown);
 Oval(CX+214,Y+42,13,18,Yellow);
 Box(CX+196,Y+40,8,8,Yellow);
 Box(CX+203,Y+59,15,10,Yellow);
 Oval(CX+218,Y+25,20,8,Blue); Box(CX+188,Y+28,33,4,Blue);
 SetColor(Black); Circle(CX+205,Y+39,1);
 Stroke(199,50,207,51,Black);
 Box(CX+204,Y+68,34,60,Blue);
 For J:=0 To 10 Do Begin
  { Both forearms extend toward the stopwatch in front of him. }
  Stroke(207,73+J,177,94+J,Blue);
  Stroke(232,79+J,211,115+J,Blue);
  Stroke(211,115+J,143,107+J,Yellow);
  Stroke(177,94+J,173,81+J,Yellow);
 End;
 Box(CX+207,Y+128,11,26,Black); Box(CX+226,Y+128,11,26,Black);
 { Large stopwatch, held at both sides; crown and thumb press above. }
 Box(CX+145,Y+39,10,9,Black); Box(CX+141,Y+36,18,5,DarkGray);
 Oval(CX+150,Y+77,30,31,Black);
 Oval(CX+150,Y+77,27,28,White);
 SetColor(Blue); Circle(CX+150,Y+77,24);
 Stroke(150,53,150,58,Black); Stroke(150,96,150,101,Black);
 Stroke(126,77,131,77,Black); Stroke(169,77,174,77,Black);
 Stroke(150,77,150,61,Red); Stroke(150,77,162,83,Black);
 Oval(CX+150,Y+77,2,2,Black);
 { Fingers overlap the case so the grip is visible. }
 Oval(CX+175,Y+75,6,11,Yellow);
 Oval(CX+133,Y+100,10,5,Yellow);
 Stroke(171,71,178,72,Brown); Stroke(171,75,178,76,Brown);
 Stroke(129,98,137,99,Brown); Stroke(129,102,137,103,Brown);
 SetColor(DarkGray); Rectangle(CX-264,Y,CX+263,Y+153);
End;


Procedure Notice(Title, MessageText: String);
Var X,Y,W,H,J,Start,Row,MX,MY,B,PB,ArtH: Integer; K: Char; Done: Boolean;
Begin
 W:=SW-60; If W>600 Then W:=600;
 ArtH:=0; If Title='A propos de PMeter' Then ArtH:=168;
 H:=90+ArtH; For J:=1 To Length(MessageText) Do If MessageText[J]=#10 Then Inc(H,18);
 X:=(SW-W) Div 2; Y:=(SH-H) Div 2;
 MouseHide; Box(X,Y,W,H,LightGray); SetColor(Black); Rectangle(X,Y,X+W,Y+H);
 Box(X+1,Y+1,W-1,20,Blue); Txt(X+8,Y+6,White,Title);
 If ArtH>0 Then DrawAboutRace(X+W Div 2,Y+27);
 Start:=1; Row:=0;
 For J:=1 To Length(MessageText)+1 Do
  If (J>Length(MessageText)) Or (MessageText[J]=#10) Then Begin
   Txt(X+14,Y+34+ArtH+Row*18,Black,Fit(Copy(MessageText,Start,J-Start),W-28));
   Start:=J+1; Inc(Row);
  End;
 Button(X+W Div 2-35,Y+H-32,70,'OK'); MouseShow;
 MouseRead(MX,MY,PB); Done:=False;
 Repeat
  If KeyPressed Then Begin
   K:=ReadKey; If K=#0 Then ReadKey
   Else If (K=#13) Or (K=#27) Or (K=' ') Then Done:=True;
  End;
  MouseRead(MX,MY,B);
  If ((B And 1)<>0) And ((PB And 1)=0) And
    (MX>=X+W Div 2-35) And (MX<=X+W Div 2+35) And
    (MY>=Y+H-32) And (MY<=Y+H-8) Then Done:=True;
  PB:=B; Delay(10);
 Until Done;
 Repeat MouseRead(MX,MY,B); Delay(5); Until (B And 1)=0;
 PrevMouse:=0; DrawUI;
End;

Function Confirm(S: String): Boolean;
Var X,Y,W,MX,MY,B,PB: Integer; K: Char; Done,OK: Boolean;
Begin
 W:=SW-60; If W>560 Then W:=560;
 X:=(SW-W) Div 2; Y:=(SH-112) Div 2;
 MouseHide; Box(X,Y,W,112,LightGray); SetColor(Black); Rectangle(X,Y,X+W,Y+112);
 Box(X+1,Y+1,W-1,20,Blue); Txt(X+8,Y+6,White,'Confirmation');
 Txt(X+12,Y+38,Black,Fit(S,W-24));
 Button(X+W-184,Y+74,76,'Oui (O)'); Button(X+W-98,Y+74,86,'Non (N)'); MouseShow;
 MouseRead(MX,MY,PB); Done:=False; OK:=False;
 Repeat
  If KeyPressed Then Begin
   K:=ReadKey; If K=#0 Then ReadKey
   Else If (K='o') Or (K='O') Then Begin OK:=True; Done:=True; End
   Else If (K='n') Or (K='N') Or (K=#27) Or (K=#13) Then Done:=True;
  End;
  MouseRead(MX,MY,B);
  If ((B And 1)<>0) And ((PB And 1)=0) And (MY>=Y+74) And (MY<=Y+98) Then Begin
   If (MX>=X+W-184) And (MX<X+W-108) Then Begin OK:=True; Done:=True; End;
   If (MX>=X+W-98) And (MX<X+W-12) Then Done:=True;
  End;
  PB:=B; Delay(10);
 Until Done;
 Repeat MouseRead(MX,MY,B); Delay(5); Until (B And 1)=0;
 PrevMouse:=0; Confirm:=OK; DrawUI;
End;

Procedure ClearResults;
Begin ResultCount:=0; ResultTop:=0; TotalSamples:=0; FailedSamples:=0; TotalTime:=0; End;

Procedure NewPlan;
Begin
 FillChar(Nodes,SizeOf(Nodes),0);
 NodeCount:=1; Selected:=0; TreeTop:=0; FocusField:=0;
 Nodes[0].Name:='Plan de test'; Nodes[0].Enabled:=True; Nodes[0].Loops:=1;
 Nodes[0].Parent:=-1; PlanPath:=''; Changed:=False;
 ClearResults; StatusText:='Ajoutez un groupe, puis un test fichier ou programme.';
End;

Function KindName(K: Integer): String;
Begin
 Case K Of
  0: KindName:='Plan de test'; 1: KindName:='Groupe de repetitions';
  2: KindName:='Ouverture de fichier'; 3: KindName:='Execution de programme';
 Else KindName:='Inconnu'; End;
End;

Procedure AddNode(K: Integer);
Var P,At,J: Integer;
Begin
 If NodeCount=MAX_NODES Then Begin StatusText:='Limite de 48 elements atteinte.'; Exit; End;
 P:=Selected;
 If K=1 Then P:=0
 Else Begin
  If Nodes[P].Kind>=2 Then P:=Nodes[P].Parent;
  If Nodes[P].Kind<>1 Then Begin StatusText:='Selectionnez ou ajoutez un groupe avant le test.'; Exit; End;
 End;
 At:=P+1;
 If K=1 Then At:=NodeCount
 Else While (At<NodeCount) And (Nodes[At].Kind>=2) Do Inc(At);
 For J:=NodeCount DownTo At+1 Do Nodes[J]:=Nodes[J-1];
 Inc(NodeCount);
 For J:=0 To NodeCount-1 Do
  If (J<>At) And (Nodes[J].Parent>=At) Then Inc(Nodes[J].Parent);
 FillChar(Nodes[At],SizeOf(TNode),0);
 Nodes[At].Kind:=K; Nodes[At].Parent:=P; Nodes[At].Loops:=1;
 Nodes[At].Enabled:=True; Nodes[At].Name:=KindName(K);
 Selected:=At; Changed:=True; StatusText:='Element ajoute. Cliquez sur les champs pour le configurer.';
End;

Procedure EditField(F: Integer);
Var S: String; V,E: Integer;
Begin
 If (F=1) And (Nodes[Selected].Kind<2) Then Exit;
 If (F>=3) And (Selected=0) Then Exit;
 S:='';
 Case F Of
  0:S:=Nodes[Selected].Name; 1:S:=Nodes[Selected].Target;
  2:S:=Nodes[Selected].Args; 3:S:=NStr(Nodes[Selected].Loops);
  4:S:=NStr(Nodes[Selected].PauseMS);
 End;
 If Not Prompt('Modifier '+KindName(Nodes[Selected].Kind),'Nouvelle valeur :',S) Then Exit;
 If F=0 Then Begin
  If S='' Then Begin StatusText:='Le nom ne peut pas etre vide.'; Exit; End;
  Nodes[Selected].Name:=Copy(S,1,64);
 End;
 If F=1 Then Nodes[Selected].Target:=S;
 If F=2 Then Nodes[Selected].Args:=Copy(S,1,120);
 If F>=3 Then Begin
  Val(S,V,E);
  If (E<>0) Or (V<0) Or ((F=3) And (V=0)) Then Begin
   StatusText:='Nombre invalide : repetitions 1..32767, pause 0..32767.'; Exit;
  End;
  If F=3 Then Nodes[Selected].Loops:=V Else Nodes[Selected].PauseMS:=V;
 End;
 Changed:=True;
End;

Function SavePlan: Boolean;
Var F: Text; Path: String; J: Integer; IO: Word; R: SearchRec;
Begin
 SavePlan:=False; Path:=PlanPath; If Path='' Then Path:='plan.pmt';
 If Not Prompt('Enregistrer le plan','Fichier du plan (.PMT) :',Path) Then Exit;
 If Path='' Then Exit;
 FindFirst(Path,AnyFile,R);
 If DosError=0 Then If Not Confirm('Remplacer ce fichier ?') Then Exit;
 Assign(F,Path); {$I-} Rewrite(F); IO:=IOResult; {$I+}
 If IO<>0 Then Begin StatusText:='Impossible de creer le plan : '+NStr(IO); Exit; End;
 {$I-}
 WriteLn(F,PLAN_MAGIC); WriteLn(F,NodeCount);
 For J:=0 To NodeCount-1 Do With Nodes[J] Do Begin
  WriteLn(F,Kind,' ',Parent,' ',Loops,' ',PauseMS,' ',Ord(Enabled));
  WriteLn(F,Name); WriteLn(F,Target); WriteLn(F,Args);
 End;
 IO:=IOResult; Close(F); If IOResult<>0 Then IO:=1;
 {$I+}
 If IO<>0 Then Begin StatusText:='Erreur pendant l''enregistrement.'; Exit; End;
 PlanPath:=Path; Changed:=False; SavePlan:=True; StatusText:='Plan enregistre : '+Path;
End;

Procedure LoadPlan;
Var F: Text; Path,S: String; N,J,Flag,LastGroup: Integer; IO: Word; Valid: Boolean;
Begin
 If Changed Then If Not Confirm('Abandonner les modifications ?') Then Exit;
 Path:='plan.pmt'; If Not Prompt('Ouvrir un plan','Fichier du plan (.PMT) :',Path) Then Exit;
 Assign(F,Path); {$I-} Reset(F); IO:=IOResult; {$I+}
 If IO<>0 Then Begin StatusText:='Impossible d''ouvrir le plan : '+NStr(IO); Exit; End;
 FillChar(DraftNodes,SizeOf(DraftNodes),0); Valid:=True;
 {$I-} ReadLn(F,S); ReadLn(F,N); IO:=IOResult; {$I+}
 Valid:=(IO=0) And (S=PLAN_MAGIC) And (N>=1) And (N<=MAX_NODES);
 J:=0; LastGroup:=0;
 While Valid And (J<N) Do Begin
  With DraftNodes[J] Do Begin
   {$I-}
   ReadLn(F,Kind,Parent,Loops,PauseMS,Flag);
   ReadLn(F,S); Name:=Copy(S,1,64);
   ReadLn(F,Target); ReadLn(F,Args); IO:=IOResult;
   {$I+}
   Enabled:=Flag=1;
   Valid:=(IO=0) And (Kind>=0) And (Kind<=3) And (Loops>0) And
          (PauseMS>=0) And (Name<>'') And ((Flag=0) Or (Flag=1));
   If J=0 Then Valid:=Valid And (Kind=0) And (Parent=-1)
   Else Begin
    Valid:=Valid And (Kind>0) And (Parent>=0) And (Parent<J);
    If Valid Then
     If Kind=1 Then Begin Valid:=Parent=0; LastGroup:=J; End
     Else Valid:=(Parent=LastGroup) And (DraftNodes[Parent].Kind=1);
   End;
  End;
  Inc(J);
 End;
 {$I-} Close(F); IO:=IOResult; {$I+}
 If Not Valid Then Begin StatusText:='Plan invalide ou incomplet : document actuel conserve.'; Exit; End;
 Nodes:=DraftNodes; NodeCount:=N; Selected:=0; TreeTop:=0;
 ClearResults; Changed:=False; PlanPath:=Path; StatusText:='Plan charge : '+Path;
End;

Procedure DeleteNode;
Var Last,J,Removed: Integer;
Begin
 If Selected=0 Then Begin StatusText:='La racine du plan ne peut pas etre supprimee.'; Exit; End;
 If Not Confirm('Supprimer cet element et ses tests ?') Then Exit;
 Last:=Selected;
 If Nodes[Selected].Kind=1 Then
  While (Last+1<NodeCount) And (Nodes[Last+1].Kind>=2) Do Inc(Last);
 Removed:=Last-Selected+1;
 For J:=Selected To NodeCount-Removed-1 Do Begin
  Nodes[J]:=Nodes[J+Removed];
  If Nodes[J].Parent>Last Then Dec(Nodes[J].Parent,Removed);
 End;
 Dec(NodeCount,Removed); Dec(Selected); Changed:=True;
End;

Procedure DrawIcon(X,Y,K: Integer);
Var Q: Integer;
Begin
 SetColor(Black);
 Case K Of
  0:Begin Box(X+5,Y+3,13,18,White); Rectangle(X+5,Y+3,X+18,Y+21);
    Line(X+8,Y+8,X+15,Y+8); Line(X+8,Y+12,X+15,Y+12); End;
  1:Begin Box(X+3,Y+8,21,13,Yellow); Rectangle(X+3,Y+8,X+24,Y+21);
    Rectangle(X+3,Y+4,X+13,Y+8); End;
  2:Begin Box(X+4,Y+4,19,18,Blue); Box(X+7,Y+4,12,7,White);
    Box(X+8,Y+15,11,6,LightGray); End;
  3:Begin SetColor(Blue); Line(X+13,Y+4,X+13,Y+21); Line(X+5,Y+12,X+21,Y+12); End;
  4:Begin Box(X+3,Y+6,22,14,Yellow); Rectangle(X+3,Y+6,X+25,Y+20);
    Line(X+9,Y+6,X+9,Y+20); Line(X+18,Y+6,X+18,Y+20); End;
  5:Begin Box(X+5,Y+3,16,19,White); Rectangle(X+5,Y+3,X+21,Y+22);
    SetColor(Blue); Line(X+8,Y+9,X+17,Y+9); Line(X+8,Y+14,X+17,Y+14); End;
  6:Begin Line(X+4,Y+21,X+24,Y+21); Box(X+7,Y+13,4,8,Blue);
    Box(X+14,Y+7,4,14,Green); SetColor(Red); Line(X+5,Y+4,X+24,Y+22); End;
  7:Begin SetColor(Green); For Q:=0 To 14 Do Line(X+7,Y+5+Q,X+7+(7-Abs(Q-7))*2,Y+5+Q); End;
  8:Begin Box(X+6,Y+6,15,15,Red); End;
  9:Begin SetColor(Red); Line(X+7,Y+6,X+21,Y+20); Line(X+21,Y+6,X+7,Y+20); End;
  10:Begin SetColor(Blue); Circle(X+14,Y+13,10); Txt(X+11,Y+9,Blue,'?'); End;
 End;
End;

Procedure DrawField(F,Y: Integer; LabelText,Value: String; Enabled: Boolean);
Var C: Integer;
Begin
 C:=Black; If Not Enabled Then C:=DarkGray;
 Txt(SplitX+18,Y,C,LabelText);
 Box(SplitX+18,Y+15,SW-SplitX-38,25,White);
 SetColor(DarkGray); If FocusField=F Then SetColor(Blue);
 Rectangle(SplitX+18,Y+15,SW-20,Y+40);
 Txt(SplitX+24,Y+24,C,Fit(Value,SW-SplitX-50));
End;

Function MenuCount(M: Integer): Integer;
Begin Case M Of 0:MenuCount:=4; 1:MenuCount:=3; 2:MenuCount:=3;
 3:MenuCount:=2; 4:MenuCount:=2; Else MenuCount:=2; End; End;

Function MenuLabel(M,J: Integer): String;
Begin
 MenuLabel:='';
 Case M Of
  0:Case J Of 0:MenuLabel:='Nouveau       Ctrl+N'; 1:MenuLabel:='Ouvrir        Ctrl+O';
    2:MenuLabel:='Enregistrer   Ctrl+S'; 3:MenuLabel:='Quitter       Alt+X'; End;
  1:Case J Of 0:MenuLabel:='Modifier      Entree'; 1:MenuLabel:='Activer / desactiver'; 2:MenuLabel:='Supprimer     Suppr'; End;
  2:Case J Of 0:MenuLabel:='Groupe de repetitions'; 1:MenuLabel:='Test fichier'; 2:MenuLabel:='Test programme'; End;
  3:Case J Of 0:MenuLabel:='Demarrer      F5'; 1:MenuLabel:='Arreter       Echap'; End;
  4:Case J Of 0:MenuLabel:='Effacer les resultats'; 1:MenuLabel:='Exporter CSV'; End;
  5:Case J Of 0:MenuLabel:='Guide         F1'; 1:MenuLabel:='A propos'; End;
 End;
End;

Function MenuTitleAt(X,Y: Integer): Integer;
Var J: Integer;
Begin
 MenuTitleAt:=-1;
 If (Y<22) Or (Y>=46) Then Exit;
 For J:=0 To 5 Do
  If (X>=MenuX[J]-4) And (X<MenuX[J]+Length(MenuTitles[J])*8+12) Then Begin
   MenuTitleAt:=J; Exit;
  End;
End;

Function MenuItemAt(X,Y,M: Integer): Integer;
Var LeftX,J: Integer;
Begin
 MenuItemAt:=-1; If (M<0) Or (M>5) Then Exit;
 LeftX:=MenuX[M]; If LeftX+232>SW Then LeftX:=SW-232;
 If (X<LeftX+2) Or (X>=LeftX+230) Or (Y<48) Then Exit;
 J:=(Y-48) Div 24;
 If J<MenuCount(M) Then MenuItemAt:=J;
End;

Procedure UpdateMenuHover(X,Y: Integer);
Var M,Item,OldMenu: Integer;
Begin
 M:=MenuTitleAt(X,Y); OldMenu:=OpenMenu;
 { An open menu follows the mouse across the menu bar, like PAINT. }
 If (OpenMenu>=0) And (M>=0) Then OpenMenu:=M;
 Item:=MenuItemAt(X,Y,OpenMenu);
 If (M<>HoverMenu) Or (Item<>HoverItem) Or (OldMenu<>OpenMenu) Then Begin
  HoverMenu:=M; HoverItem:=Item; DrawUI;
 End;
End;

Procedure DrawUI;
Var J,Y,RH,Indent,K,C,Base: Integer; S: String;
Begin
 MouseHide;
 Box(0,0,SW,SH,LightGray);
 Box(0,0,SW,22,Blue);
 S:='PMeter - '+Nodes[0].Name; If Changed Then S:=S+' *';
 Txt(8,7,White,Fit(S,SW-16));
 For J:=0 To 5 Do Begin
  C:=Black;
  If (J=OpenMenu) Or (J=HoverMenu) Then Begin
   Box(MenuX[J]-4,24,Length(MenuTitles[J])*8+16,20,Blue); C:=White;
  End;
  Txt(MenuX[J],30,C,MenuTitles[J]);
 End;
 SetColor(DarkGray); Line(0,46,SW,46);
 For J:=0 To 10 Do Begin
  Button(5+J*34,50,30,''); DrawIcon(6+J*34,50,J);
 End;
 Txt(384,60,Blue,'PMeter 1.0');
 Box(4,84,SplitX-8,SH-112,White);
 Txt(12,92,DarkGray,'PLAN DE TEST');
 RH:=(SH-142) Div 22;
 If Selected<TreeTop Then TreeTop:=Selected;
 If Selected>=TreeTop+RH Then TreeTop:=Selected-RH+1;
 For J:=TreeTop To NodeCount-1 Do If J<TreeTop+RH Then Begin
  Y:=114+(J-TreeTop)*22; K:=Nodes[J].Kind;
  If J=Selected Then Box(6,Y,SplitX-12,22,Blue);
  Indent:=0; If K=1 Then Indent:=12 Else If K>=2 Then Indent:=24;
  C:=Black; If J=Selected Then C:=White Else If Not Nodes[J].Enabled Then C:=DarkGray;
  S:='[+] '; If K>=2 Then S:=' -  ';
  If Not Nodes[J].Enabled Then S:='[ ] ';
  Txt(12+Indent,Y+7,C,Fit(S+Nodes[J].Name,SplitX-24-Indent));
 End;
 Base:=SH-170; If Base<400 Then Base:=400;
 Txt(SplitX+18,94,Blue,KindName(Nodes[Selected].Kind));
 DrawField(0,115,'Nom :',Nodes[Selected].Name,True);
 DrawField(1,163,'Chemin du fichier / programme :',Nodes[Selected].Target,Nodes[Selected].Kind>=2);
 DrawField(2,211,'Commentaires / arguments du programme :',Nodes[Selected].Args,True);
 DrawField(3,259,'Repetitions (execution sequentielle) :',NStr(Nodes[Selected].Loops),Nodes[Selected].Kind>0);
 DrawField(4,307,'Pause entre repetitions (ms) :',NStr(Nodes[Selected].PauseMS),Nodes[Selected].Kind>0);
 S:='[X] Active'; If Not Nodes[Selected].Enabled Then S:='[ ] Active';
 Txt(SplitX+20,357,Black,S);
 Txt(SplitX+18,378,DarkGray,'Cliquer un champ ou Tab / Entree pour modifier.');
 Box(SplitX+12,Base,SW-SplitX-24,22,DarkGray);
 Txt(SplitX+18,Base+7,White,'RESULTATS  '+NStr(TotalSamples)+' tests / '+NStr(FailedSamples)+' erreurs');
 Txt(SplitX+18,Base+28,Black,'Test                       Temps(ms)  Code');
 For J:=ResultTop+1 To ResultCount Do If J<=ResultTop+(SH-Base-64) Div 16 Then Begin
  Y:=Base+45+(J-ResultTop-1)*16;
  C:=Green; If Results[J].Code<>0 Then C:=Red;
  Txt(SplitX+18,Y,C,Fit(Results[J].Name,SW-SplitX-192));
  Txt(SW-166,Y,C,NStr(Results[J].Duration*10));
  Txt(SW-78,Y,C,NStr(Results[J].Code));
 End;
 Box(0,SH-24,SW,24,DarkGray); Txt(7,SH-16,White,Fit(StatusText,SW-14));
 If OpenMenu>=0 Then Begin
  Y:=46; J:=MenuX[OpenMenu]; If J+232>SW Then J:=SW-232;
  Box(J,Y,232,MenuCount(OpenMenu)*24+4,LightGray);
  SetColor(Black); Rectangle(J,Y,J+232,Y+MenuCount(OpenMenu)*24+4);
  For K:=0 To MenuCount(OpenMenu)-1 Do Begin
   C:=Black;
   If K=HoverItem Then Begin Box(J+2,Y+2+K*24,228,24,Blue); C:=White; End;
   Txt(J+10,Y+10+K*24,C,MenuLabel(OpenMenu,K));
  End;
 End;
 MouseShow;
End;

Function Elapsed(T: LongInt): LongInt;
Var D: LongInt;
Begin D:=GetCurrTime-T; If D<0 Then D:=D+8640000; Elapsed:=D; End;

Procedure PollStop;
Var X,Y,B: Integer; K: Char;
Begin
 If KeyPressed Then Begin K:=ReadKey; If K=#0 Then ReadKey Else If K=#27 Then StopRun:=True; End;
 MouseRead(X,Y,B);
 If ((B And 1)<>0) And (X>=277) And (X<=307) And (Y>=50) And (Y<=74) Then StopRun:=True;
End;

Procedure PauseRun(MS: Integer);
Var T: LongInt;
Begin
 T:=GetCurrTime;
 While (Elapsed(T)*10<MS) And Not StopRun Do Begin PollStop; Delay(5); End;
End;

Procedure RunPlan;
Var G,J,L,R,Z: Integer; F: File; Code: Word; T,D: LongInt; Valid: Boolean;
Begin
 Valid:=False;
 For J:=1 To NodeCount-1 Do If (Nodes[J].Kind>=2) And Nodes[J].Enabled And
  Nodes[Nodes[J].Parent].Enabled And Nodes[0].Enabled Then Begin
   If Nodes[J].Target='' Then Begin StatusText:='Chemin manquant : '+Nodes[J].Name; Exit; End;
   Valid:=True;
  End;
 If Not Valid Then Begin StatusText:='Aucun test actif. Ajoutez un groupe et un test.'; Exit; End;
 ClearResults; StopRun:=False;
 For G:=1 To NodeCount-1 Do If (Nodes[G].Kind=1) And Nodes[G].Enabled Then
  For L:=1 To Nodes[G].Loops Do If Not StopRun Then Begin
   For J:=1 To NodeCount-1 Do If (Nodes[J].Parent=G) And Nodes[J].Enabled Then
    For R:=1 To Nodes[J].Loops Do If Not StopRun Then Begin
     StatusText:='Execution : '+Nodes[J].Name+' - Echap ou carre rouge : arreter'; DrawUI; PollStop;
     If Not StopRun Then Begin
      T:=GetCurrTime; Code:=0;
      If Nodes[J].Kind=2 Then Begin
       Assign(F,Nodes[J].Target); {$I-} Reset(F,1); Code:=IOResult; {$I+}
       If Code=0 Then Begin {$I-} Close(F); Code:=IOResult; {$I+} End;
      End Else Begin
       SwapVectors; Exec(Nodes[J].Target,Nodes[J].Args); SwapVectors;
       Code:=DosError; If Code=0 Then Code:=DosExitCode;
      End;
      D:=Elapsed(T); Inc(TotalSamples); Inc(TotalTime,D);
      If Code<>0 Then Inc(FailedSamples);
      If ResultCount=MAX_RESULTS Then Begin
       For Z:=1 To MAX_RESULTS-1 Do Results[Z]:=Results[Z+1]; Dec(ResultCount);
      End;
      Inc(ResultCount); Results[ResultCount].Name:=Nodes[J].Name;
      Results[ResultCount].Duration:=D; Results[ResultCount].Code:=Code;
      Z:=SH-170; If Z<400 Then Z:=400;
      ResultTop:=ResultCount-(SH-Z-64) Div 16; If ResultTop<0 Then ResultTop:=0;
      PauseRun(Nodes[J].PauseMS);
     End;
    End;
   If Not StopRun Then PauseRun(Nodes[G].PauseMS);
  End;
 StatusText:='Termine : '+NStr(TotalSamples)+' tests, '+NStr(FailedSamples)+' erreurs, '+NStr(TotalTime*10)+' ms';
 If StopRun Then StatusText:='Arrete. '+StatusText;
End;

Function CSV(S: String): String;
Var J: Integer; V: String;
Begin
 V:='"'; For J:=1 To Length(S) Do Begin
  If S[J]='"' Then V:=V+'"'; V:=V+S[J];
 End;
 CSV:=V+'"';
End;

Procedure ExportResults;
Var F: Text; Path: String; J: Integer; IO: Word; R: SearchRec;
Begin
 Path:='resultats.csv'; If Not Prompt('Exporter les resultats','Fichier CSV (200 derniers tests) :',Path) Then Exit;
 FindFirst(Path,AnyFile,R); If DosError=0 Then If Not Confirm('Remplacer ce fichier ?') Then Exit;
 Assign(F,Path); {$I-} Rewrite(F); IO:=IOResult; {$I+}
 If IO<>0 Then Begin StatusText:='Impossible de creer le CSV.'; Exit; End;
 {$I-} WriteLn(F,'test;temps_ms;code');
 For J:=1 To ResultCount Do WriteLn(F,CSV(Results[J].Name),';',Results[J].Duration*10,';',Results[J].Code);
 IO:=IOResult; Close(F); If IOResult<>0 Then IO:=1; {$I+}
 If IO=0 Then StatusText:='Resultats exportes : '+Path Else StatusText:='Erreur d''ecriture du CSV.';
End;

Procedure Action(Cmd: Integer);
Begin
 OpenMenu:=-1; HoverItem:=-1;
 Case Cmd Of
  0:Begin If Changed Then If Not Confirm('Abandonner les modifications ?') Then Exit; NewPlan; End;
  1:LoadPlan;
  2:If SavePlan Then StatusText:='Plan enregistre : '+PlanPath;
  3:AddNode(1); 4:AddNode(2); 5:AddNode(3);
  6:RunPlan; 7:StopRun:=True; 8:DeleteNode;
  9:Notice('Guide PMeter',
   '1. Ajouter un groupe, puis un test fichier ou programme.'+#10+
   '2. Cliquer les champs pour saisir le chemin et les repetitions.'+#10+
   '3. F5 lance le plan. Echap / carre rouge demande l''arret.'+#10+
   'Les groupes sont sequentiels. Un programme doit se terminer.'+#10+
   'Ctrl+N/O/S : nouveau / ouvrir / enregistrer le plan .PMT.'+#10+
   'PgUp/PgDn : resultats. Menu Resultats : export CSV.');
  10:Notice('A propos de PMeter',
   'PMeter 1.0 - Plans de test et mesures de duree'+#10+
   'Auteur : Sylvain Maltais'+#10+
   'Date de conception : 2022'+#10+
   'Turbo Pascal / Free Pascal - www.gladir.com/dev-cools');
  11:Begin If Changed Then If Not Confirm('Quitter sans enregistrer ?') Then Exit; AppDone:=True; End;
  12:EditField(FocusField);
  13:Begin Nodes[Selected].Enabled:=Not Nodes[Selected].Enabled; Changed:=True; End;
  14:ClearResults;
  15:ExportResults;
 End;
 DrawUI;
End;

Procedure MenuAction(M,J: Integer);
Begin
 Case M Of
  0:Case J Of 0:Action(0); 1:Action(1); 2:Action(2); 3:Action(11); End;
  1:Case J Of 0:Action(12); 1:Action(13); 2:Action(8); End;
  2:Action(J+3);
  3:Action(J+6);
  4:Action(J+14);
  5:If J=0 Then Action(9) Else Action(10);
 End;
End;

Procedure Click(X,Y: Integer);
Var J,M,Hit: Integer;
Begin
 J:=MenuTitleAt(X,Y);
 If J>=0 Then Begin
  If OpenMenu=J Then OpenMenu:=-1 Else OpenMenu:=J;
  HoverItem:=-1; DrawUI; Exit;
 End;
 If OpenMenu>=0 Then Begin
  M:=OpenMenu; Hit:=MenuItemAt(X,Y,M);
  OpenMenu:=-1; HoverItem:=-1;
  If Hit>=0 Then MenuAction(M,Hit);
  DrawUI; Exit;
 End;
 If (Y>=50) And (Y<=74) And (X>=5) And (X<379) Then Begin
  J:=(X-5) Div 34;
  Case J Of 0..5:Action(J); 6:Action(14); 7:Action(6); 8:Action(7); 9:Action(8); 10:Action(10); End;
  { 3=group, 4=file, 5=program, 6=clear results, 7=run. }
  Exit;
 End;
 If (X<SplitX) And (Y>=114) And (Y<SH-28) Then Begin
  J:=TreeTop+(Y-114) Div 22; If J<NodeCount Then Begin Selected:=J; FocusField:=0; End;
  DrawUI; Exit;
 End;
 If (X>=SplitX+18) And (X<SW-20) Then Begin
  If (Y>=130) And (Y<=347) Then Begin
   J:=(Y-130) Div 48;
   If ((Y-130) Mod 48<=25) And (J<=4) Then Begin
    If (J=1) And (Nodes[Selected].Kind<2) Then Exit;
    If (J>=3) And (Selected=0) Then Exit;
    FocusField:=J; EditField(J); DrawUI;
   End;
  End Else If (Y>=350) And (Y<=372) Then Action(13);
 End;
End;

Procedure Keyboard;
Var K,E: Char;
Begin
 K:=ReadKey; E:=#0; If K=#0 Then E:=ReadKey;
 If K=#0 Then Begin
  Case Ord(E) Of
   59:Action(9); 63:Action(6); 83:Action(8); 45:Action(11);
   72:If Selected>0 Then Dec(Selected);
   80:If Selected<NodeCount-1 Then Inc(Selected);
   73:Begin Dec(ResultTop,5); If ResultTop<0 Then ResultTop:=0; End;
   81:Begin Inc(ResultTop,5); If ResultTop>=ResultCount Then ResultTop:=ResultCount-1; If ResultTop<0 Then ResultTop:=0; End;
  End;
 End Else Case K Of
  #14:Action(0); #15:Action(1); #19:Action(2);
  #9:FocusField:=(FocusField+1) Mod 5;
  #13:Action(12); #27:OpenMenu:=-1;
 End;
 DrawUI;
End;

Procedure GraphStart;
Var ErrCode: Integer;
Begin
 {$IFDEF FPC} GDriver:=D8bit; GMode:=m800x600;
 {$ELSE} GDriver:=VGA; GMode:=VGAHi; {$ENDIF}
 InitGraph(GDriver,GMode,''); ErrCode:=GraphResult;
 If ErrCode<>grOk Then Begin WriteLn('Erreur graphique : ',GraphErrorMsg(ErrCode)); Halt(1); End;
 SW:=GetMaxX+1; SH:=GetMaxY+1; SplitX:=SW Div 3;
 MouseInit; MouseShow;
End;

Procedure RunGUI;
Var X,Y,B,J,MXPos,Hover: Integer; S: String;
Begin
 GraphStart; NewPlan; OpenMenu:=-1; HoverMenu:=-1; HoverItem:=-1; AppDone:=False; PrevMouse:=0; LastHover:=-1;
 MenuTitles[0]:='Fichier'; MenuTitles[1]:='Edition'; MenuTitles[2]:='Ajouter';
 MenuTitles[3]:='Execution'; MenuTitles[4]:='Resultats'; MenuTitles[5]:='?';
 MXPos:=10; For J:=0 To 5 Do Begin MenuX[J]:=MXPos; Inc(MXPos,Length(MenuTitles[J])*8+24); End;
 DrawUI;
 Repeat
  If KeyPressed Then Keyboard;
  MouseRead(X,Y,B);
  UpdateMenuHover(X,Y);
  If ((B And 1)<>0) And ((PrevMouse And 1)=0) Then Click(X,Y);
  Hover:=-1;
  If (Y>=50) And (Y<=74) And (X>=5) And (X<379) Then Hover:=(X-5) Div 34;
  If Hover<>LastHover Then Begin
   S:=StatusText;
   Case Hover Of
    0:S:='Nouveau plan (Ctrl+N)'; 1:S:='Ouvrir un plan (Ctrl+O)';
    2:S:='Enregistrer le plan (Ctrl+S)'; 3:S:='Ajouter un groupe de repetitions';
    4:S:='Ajouter un test d''ouverture de fichier'; 5:S:='Ajouter un test d''execution de programme';
    6:S:='Effacer les resultats'; 7:S:='Demarrer le plan (F5)';
    8:S:='Demander l''arret (Echap)'; 9:S:='Supprimer l''element selectionne'; 10:S:='A propos de PMeter';
   End;
   MouseHide; Box(0,SH-24,SW,24,DarkGray); Txt(7,SH-16,White,Fit(S,SW-14)); MouseShow;
   LastHover:=Hover;
  End;
  PrevMouse:=B; Delay(10);
 Until AppDone;
 MouseHide; CloseGraph;
End;

BEGIN
 If ParamCount=0 Then RunGUI Else RunCLI;
END.
