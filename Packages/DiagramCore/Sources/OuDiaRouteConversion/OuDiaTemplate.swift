enum OuDiaTemplate {
    /// OuDia 1.02 で開ける最小の構成。
    static let newFileText = """
        FileType=OuDia.1.02
        Rosen.
        Rosenmei=
        Ressyasyubetsu.
        Syubetsumei=普通
        JikokuhyouMojiColor=00000000
        JikokuhyouFontIndex=0
        DiagramSenColor=00000000
        DiagramSenStyle=SenStyle_Jissen
        StopMarkDrawType=EStopMarkDrawType_DrawOnStop
        .
        Dia.
        DiaName=平日
        Kudari.
        .
        Nobori.
        .
        .
        KitenJikoku=400
        DiagramDgrYZahyouKyoriDefault=60
        Comment=
        .
        DispProp.
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック;Bold=1
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック;Itaric=1
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック;Bold=1;Itaric=1
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        JikokuhyouFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        JikokuhyouVFont=PointTextHeight=9;Facename=@ＭＳ ゴシック
        DiaEkimeiFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        DiaJikokuFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        DiaRessyaFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        CommentFont=PointTextHeight=9;Facename=ＭＳ ゴシック
        DiaMojiColor=00000000
        DiaHaikeiColor=00FFFFFF
        DiaRessyaColor=00000000
        DiaJikuColor=00C0C0C0
        EkimeiLength=6
        JikokuhyouRessyaWidth=5
        .
        FileTypeAppComment=DiagramEditor

        """
        .replacing("\n", with: "\r\n")
}
