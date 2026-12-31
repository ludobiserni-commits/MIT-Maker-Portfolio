enum ModoDito {
  niente,
  spostaBolla,
  ridimensiona,
  nuovaBolla,
  spostaLasso,
  ridimensionaLasso,
  pipetta,
  spostaMedia,
  ridimensionaMedia,
}

enum LatoBolla { sopra, destro, basso, sinistro }

enum Strumento {
  penna,
  evidenziatore,
  gomma,
  gommaEvidenziatore,
  eliminaBolla,
  eliminaConnessione,
  creaConnessione,
  secchiello,
  bolleRe,
  bollaLibera,
  lasso,
  ancora, // Blocca/sblocca la posizione della bolla (ex "pin")
  spilloPosiziona, // Aggiunge uno spillo interno alla bolla per ancorare frecce
  testo,
  tabella,
  righello,
}
