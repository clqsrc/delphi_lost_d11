unit pngextra_buttonEx;

//只是将按钮无边框而已

interface

uses
  Windows, Graphics, Messages, SysUtils, Classes, Controls, pngimage, Buttons,
  Dialogs,
  ExtCtrls;

type
  TPNGButtonStyle = (pbsDefault, pbsFlat);
  //TPNGButtonLayout = (pbsImageAbove, pbsImageBellow);
  //pbsImageBackground 图片做背景, pbsImageBackground_VS 图片背景并且竖向文字
  TPNGButtonLayout = (pbsImageAbove, pbsImageBellow, pbsImageBackground, pbsImageBackground_VS);// 2013-3-28 13:57:33 clq 增加一个文字居中与图片背景合成的
  TPNGButtonState = (pbsNormal, pbsDown, pbsDisabled);

  TPNGButtonEx = class(TGraphicControl)
  private
    {Holds the property values}
    fButtonStyle: TPNGButtonStyle;
    fMouseOverControl: Boolean;
    FCaption: String;
    FButtonLayout: TPNGButtonLayout;
    FButtonState: TPNGButtonState;
    FImageDown: TPNGObject;
    fImageNormal: TPNGObject;
    fImageDisabled: TPNGObject;
    fImageOver: TPNGObject;

    // 2013-3-27 10:46:28 clq 激活状态时保留的原图片
    ImageNormal_bak: TPNGObject;
    ImageDown_bak: TPNGObject;
    ImageOver_bak: TPNGObject;
    FTextLeft: Integer;
    FTextTop: Integer;
    FParentDoubleBuffered: Boolean;



    {Procedures for setting the property values}
    procedure SetButtonStyle(const Value: TPNGButtonStyle);
    procedure SetCaption(const Value: String);
    procedure SetButtonLayout(const Value: TPNGButtonLayout);
    procedure SetButtonState(const Value: TPNGButtonState);
    procedure SetImageNormal(const Value: TPNGObject);
    procedure SetImageDown(const Value: TPNGObject);
    procedure SetImageOver(const Value: TPNGObject);
    procedure SetTextLeft(const Value: Integer);
    procedure SetTextTop(const Value: Integer);
    procedure SetParentDoubleBuffered(const Value: Boolean);
  published
    {Published properties}
    property Font;
    property Visible;
    //clq // 2013-3-18 9:36:05
    property Anchors;
    //clq
    property ParentFont;
    //clq 某些情况下要精确文字位置
    property TextLeft: Integer read FTextLeft write SetTextLeft;
    property TextTop: Integer read FTextTop write SetTextTop;


    //让父窗口 DoubleBuffered 消除闪烁
    property ParentDoubleBuffered: Boolean read FParentDoubleBuffered write SetParentDoubleBuffered;
    property ButtonLayout: TPNGButtonLayout read FButtonLayout write SetButtonLayout;
    property Caption: String read FCaption write SetCaption;
    property ImageNormal: TPNGObject read fImageNormal write SetImageNormal;
    property ImageDown: TPNGObject read FImageDown write SetImageDown;
    property ImageOver: TPNGObject read FImageOver write SetImageOver;
    property ButtonStyle: TPNGButtonStyle read fButtonStyle
      write SetButtonStyle;
    property Enabled;
    {Default events}
    property OnMouseDown;
    property OnClick;
    property OnMouseUp;
    property OnMouseMove;
    property OnDblClick;
  public
    {Public properties}
    property ButtonState: TPNGButtonState read FButtonState write SetButtonState;
  protected
    {Being painted}
    procedure Paint; override;
    {Clicked}
    procedure Click; override;
    {Mouse pressed}
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    {Mouse entering or leaving}
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    {Being enabled or disabled}
    procedure CMEnabledChanged(var Message: TMessage);
      message CM_ENABLEDCHANGED;
  public
    {Returns if the mouse is over the control}
    property IsMouseOver: Boolean read fMouseOverControl;
    {Constructor and destructor}
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    // 2013-3-27 10:42:25 clq 激活高亮状态
    procedure SetActiveButton(active:Boolean);

    procedure  WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  end;

procedure Register;
procedure MakeImageHalfTransparent(Source, Dest: TPNGObject);

implementation

procedure Register;
begin
  RegisterComponents('Samples', [TPNGButtonEx]);
end;

procedure MakeImageHalfTransparent(Source, Dest: TPNGObject);
var
  i, j: Integer;
begin
  Dest.Assign(Source);
  Dest.CreateAlpha;
  if (Dest.Header.ColorType <> COLOR_PALETTE) then
    for j := 0 to Source.Height - 1 do
      for i := 0 to Source.Width - 1 do
        Dest.AlphaScanline[j]^[i] := Dest.AlphaScanline[j]^[i] div 3;
end;

{TPNGButton implementation}

{Being created}
constructor TPNGButtonEx.Create(AOwner: TComponent);
begin
  {Calls ancestor}
  inherited Create(AOwner);
  {Creates the TPNGObjects}
  fImageNormal := TPNGObject.Create;
  fImageDown := TPNGObject.Create;
  fImageDisabled := TPNGObject.Create;
  fImageOver := TPNGObject.Create;
  {Initial properties}
  ControlStyle := ControlStyle + [csCaptureMouse];
  SetBounds(Left, Top, 23, 23);
  fMouseOverControl := False;
  fButtonLayout := pbsImageAbove;
  fButtonState := pbsNormal;
  FParentDoubleBuffered := True;
end;

destructor TPNGButtonEx.Destroy;
begin
  {Frees the TPNGObject}
  SetActiveButton(False);//要还原图片先,否则会出错
  fImageNormal.Free;
  fImageDown.Free;
  fImageDisabled.Free;
  fImageOver.Free;

  {Calls ancestor}
  inherited Destroy;
end;

{Being enabled or disabled}
procedure TPNGButtonEx.CMEnabledChanged(var Message: TMessage);
begin
  // 2014-8-21 22:06:21 clq 原有代码没判断图片是否为空//if not Enabled then MakeImageHalfTransparent(fImageNormal, fImageDisabled);
  if (not Enabled)and(fImageNormal.Empty = False) then MakeImageHalfTransparent(fImageNormal, fImageDisabled);

  if Enabled then ButtonState := pbsNormal else ButtonState := pbsDisabled
end;

{Button being painted}
procedure TPNGButtonEx.Paint;
const
  Slide: Array[false..true] of Integer = (0, 2);
var
  Area: TRect;
  TextRect: TRect;// 2013-3-29 13:51:04 竖向文字才需要
  TextSize, ImageSize: TSize;
  TextPos, ImagePos: TPoint;
  Image: TPNGObject;
  Pushed: Boolean;
begin
  {Prepares the canvas}
  Canvas.Font.Assign(Font);

  {Determines if the button is pushed}
  Pushed := (ButtonState = pbsDown) and IsMouseOver;

  {Determines the image to use}
  if (Pushed) and not fImageDown.Empty then
    Image := fImageDown
  else if IsMouseOver and not fImageOver.Empty and Enabled then
    Image := fImageOver
  else if (ButtonState = pbsDisabled) and not fImageDisabled.Empty then
    Image := fImageDisabled
  else
    Image := fImageNormal;

  {Get the elements size}
  ImageSize.cx := Image.Width;
  ImageSize.cy := Image.Height;
  Area := ClientRect;
  if Caption <> '' then
  begin
    TextSize := Canvas.TextExtent(Caption);
    ImageSize.cy := ImageSize.Cy + 4;

  //--------------------------------------------------
  // 2012-9-28 14:14:00 clq add 应当是 MarkNew 程序里有内存越界破坏了变量初始化,设计时正常而运行时不正常
  end
  else
  begin
    TextSize.cx := 0;
    TextSize.cy := 0;

  //--------------------------------------------------
  end;

  {Set the elements position}
//  ImagePos.X := (Width - ImageSize.cx) div 2 + Slide[Pushed];
//  TextPos.X := (Width - TextSize.cx) div 2 + Slide[Pushed];
  ImagePos.X := (Width - ImageSize.cx) div 2;// + Slide[Pushed];// 2014-1-7 15:10:18 clq 在最后再计算按下的位置,否则文字和图片有可能不一样
  TextPos.X  := (Width - TextSize.cx)  div 2;// + Slide[Pushed];
  case ButtonLayout of
    pbsImageAbove: begin
      ImagePos.Y := (Height - ImageSize.cy - TextSize.cy) div 2;
      TextPos.Y := ImagePos.Y + ImageSize.cy;
      end;
    pbsImageBellow: begin
      TextPos.Y := (Height - ImageSize.cy - TextSize.cy) div 2;
      ImagePos.Y := TextPos.Y + TextSize.cy;
    end;
    pbsImageBackground: begin
      //TextPos.Y := (Height - ImageSize.cy - TextSize.cy) div 2;
      TextPos.Y := (Height - TextSize.cy) div 2;
      ImagePos.Y := 0;//TextPos.Y + TextSize.cy;
      ImagePos.X := 0;
    end;
    pbsImageBackground_VS: begin
      TextSize.cy := TextSize.cx;
      TextSize.cx := Canvas.TextWidth('WW');//因为是竖向的,所以只要一个中文字符(两个英文)的宽度

      TextPos.X := (Width - TextSize.cx) div 2 + Slide[Pushed];
      TextPos.Y := (Height - TextSize.cy) div 2;

      //上面那样是居中的,实际上有可能要精确确定文字位置
      TextPos.X := TextLeft;
      TextPos.Y := TextTop;

      ImagePos.Y := 0;//TextPos.Y + TextSize.cy;
      ImagePos.X := 0;

      TextRect := Area;
      TextRect.Left := TextPos.X;
      TextRect.Right := TextRect.Left + TextSize.cx;
      TextRect.Top := TextPos.Y;

    end
  end;

  //--------------------------------------------------
  // 2014-1-7 14:49:04 有时候自动计算与图片不好对,还得手动微调整
  if ButtonLayout<>pbsImageBackground_VS then
  begin
    TextPos.X := TextPos.X + TextLeft;
    TextPos.Y := TextPos.Y + TextTop;

  end;
  //--------------------------------------------------

  ImagePos.X := ImagePos.X + Slide[Pushed];// 2014-1-7 //clq 按下位置纠正
  TextPos.X  := TextPos.X  + Slide[Pushed];// 2014-1-7

  ImagePos.Y := ImagePos.Y + Slide[Pushed];
  TextPos.Y  := TextPos.Y  + Slide[Pushed];

  {Draws the border}//clq 删除边框
//  if ButtonStyle = pbsFlat then
//  begin
//    if ButtonState <> pbsDisabled then
//      if (Pushed) then
//        Frame3D(Canvas, Area, clBtnShadow, clBtnHighlight, 1)
//      else if IsMouseOver or (ButtonState = pbsDown) then
//        Frame3D(Canvas, Area, clBtnHighlight, clBtnShadow, 1)
//  end
//  else
//    DrawButtonFace(Canvas, Area, 1, bsNew, TRUE, Pushed, FALSE);

  {Draws the elements}
  Canvas.Brush.Style := bsClear;
// 2012-9-28 14:07:24  Canvas.Draw(ImagePos.X, ImagePos.Y, Image);

  //--------------------------------------------------
  // 2012-9-28 13:53:10 clq test

  //原代码的 ImagePos.Y 计算有误

  //Canvas.TextOut(0,0,'aaa');
  //Canvas.StretchDraw(Area, Image);
//  Canvas.Draw(0, 0, Image);
  Canvas.Draw(ImagePos.X, ImagePos.Y, Image);

  //--------------------------------------------------

  if ButtonState = pbsDisabled then Canvas.Font.Color := clGrayText;

  if pbsImageBackground_VS = ButtonLayout
  then DrawText(Canvas.Handle, pchar(Caption), length(Caption), TextRect, DT_WORDBREAK OR DT_CENTER)
  else Canvas.TextRect(Area, TextPos.X, TextPos.Y, Caption)

end;

{Changing the button Layout property}
procedure TPNGButtonEx.SetButtonLayout(const Value: TPNGButtonLayout);
begin
  FButtonLayout := Value;
  Repaint
end;

{Changing the button state property}
procedure TPNGButtonEx.SetButtonState(const Value: TPNGButtonState);
begin
  FButtonState := Value;
  Repaint
end;

{Changing the button style property}
procedure TPNGButtonEx.SetButtonStyle(const Value: TPNGButtonStyle);
begin
  fButtonStyle := Value;
  Repaint
end;

{Changing the caption property}
procedure TPNGButtonEx.SetCaption(const Value: String);
begin
  FCaption := Value;
  Repaint
end;

{Changing the image property}
procedure TPNGButtonEx.SetImageNormal(const Value: TPNGObject);
begin
  fImageNormal.Assign(Value);
  MakeImageHalfTransparent(fImageNormal, fImageDisabled);
  Repaint
end;

{Setting the down image}
procedure TPNGButtonEx.SetImageDown(const Value: TPNGObject);
begin
  FImageDown.Assign(Value);
  Repaint
end;

{Setting the over image}
procedure TPNGButtonEx.SetImageOver(const Value: TPNGObject);
begin
  fImageOver.Assign(Value);
  Repaint
end;

{Mouse pressed}
procedure TPNGButtonEx.MouseDown(Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
begin
  {Changes the state and repaints}
  if (ButtonState = pbsNormal) and (Button = mbLeft) then
    ButtonState := pbsDown;
  {Calls ancestor}
  inherited
end;

{Being clicked}
procedure TPNGButtonEx.Click;
begin
  if ButtonState = pbsDown then ButtonState := pbsNormal;
  inherited Click;
end;

{Mouse released}
procedure TPNGButtonEx.MouseUp(Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
begin
  {Changes the state and repaints}
  if ButtonState = pbsDown then ButtonState := pbsNormal;
  {Calls ancestor}
  inherited
end;

{Mouse moving over the control}
procedure TPNGButtonEx.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  {In case cursor is over the button}
  if (X >= 0) and (X < ClientWidth) and (Y >= 0) and (Y <= ClientHeight) and
    (fMouseOverControl = False) and (ButtonState <> pbsDown)  then
  begin
    fMouseOverControl := True;
    Repaint;
  end;

  {Calls ancestor}
  inherited;

end;

{Mouse is now over the control}
procedure TPNGButtonEx.CMMouseEnter(var Message: TMessage);
begin
  fMouseOverControl := True;
  Repaint;

  if (Self.Parent<>nil)and(FParentDoubleBuffered = True) then Self.Parent.DoubleBuffered := True;//好象这样可以,不过有点危险//还是让上层窗口主动吧

end;

{Mouse has left the control}
procedure TPNGButtonEx.CMMouseLeave(var Message: TMessage);
begin
  fMouseOverControl := False;
  Repaint;
end;


procedure TPNGButtonEx.SetActiveButton(active: Boolean);
begin
  if active then
  begin
    if ImageNormal_bak = nil then ImageNormal_bak := fImageNormal;
    if ImageDown_bak   = nil then ImageDown_bak   := fImageDown  ;
    if ImageOver_bak   = nil then ImageOver_bak   := fImageOver  ;

    fImageNormal := fImageDown;//fImageOver;
    fImageOver := fImageDown;
  end
  else
  begin
    if ImageNormal_bak<>nil then fImageNormal := ImageNormal_bak;
    if ImageDown_bak  <>nil then fImageDown   := ImageDown_bak  ;
    if ImageOver_bak  <>nil then fImageOver   := ImageOver_bak  ;
  end;

end;

procedure TPNGButtonEx.SetTextLeft(const Value: Integer);
begin
  FTextLeft := Value;
  Self.Repaint;
end;

procedure TPNGButtonEx.SetTextTop(const Value: Integer);
begin
  FTextTop := Value;
  Self.Repaint;
end;

procedure TPNGButtonEx.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  //
  //ShowMessage('');
  //if Self.Parent<>nil then Self.Parent.DoubleBuffered := True;
  //事件到不了这里, DoubleBuffered 是可以的 
end;

procedure TPNGButtonEx.SetParentDoubleBuffered(const Value: Boolean);
begin
  FParentDoubleBuffered := Value;   
end;

end.
