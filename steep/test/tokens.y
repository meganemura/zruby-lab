class LabTokens
  token NUM PLUS STOP ERROR
  rule
    expr : NUM           { result = val[0] }
         | expr PLUS NUM { result = val[0] + val[2] }
         | expr STOP     { yyaccept }
         | expr ERROR    { yyerror }
         ;
  end
