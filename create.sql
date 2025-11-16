-- CREATE TABELA TBCLIENTE
BEGIN
  EXECUTE IMMEDIATE '
    CREATE TABLE TBCLIENTE (
      IDCLIENTE NUMBER PRIMARY KEY,
      NOME VARCHAR2(100) NOT NULL,
      EMAIL VARCHAR2(100) UNIQUE,
      CEP VARCHAR2(8),
      LOGRADOURO VARCHAR2(100),
      BAIRRO VARCHAR2(100),
      CIDADE VARCHAR2(100),
      UF VARCHAR2(2) CHECK (UF IN (
        ''AC'',''AL'',''AP'',''AM'',''BA'',''CE'',''DF'',''ES'',''GO'',''MA'',
        ''MT'',''MS'',''MG'',''PA'',''PB'',''PR'',''PE'',''PI'',''RJ'',''RN'',''RS'',''RO'',''RR'',''SC'',''SP'',''SE'',''TO''
      )),
      ATIVO NUMBER(1) DEFAULT 1,
      DTCRIACAO TIMESTAMP DEFAULT SYSTIMESTAMP,
      DTATUALIZACAO TIMESTAMP
    )
  ';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -955 THEN
      DBMS_OUTPUT.PUT_LINE('Tabela TBCLIENTE já existe.');
    ELSE
      RAISE;
    END IF;
END;
/

-- CREATE SEQUENCE SEQCLIENTE
BEGIN
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQCLIENTE START WITH 1 INCREMENT BY 1';

  EXECUTE IMMEDIATE 'GRANT SELECT ON DESENV.SEQCLIENTE TO PUBLIC';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -955 THEN
      DBMS_OUTPUT.PUT_LINE('Sequence SEQCLIENTE já existe.');
    ELSE
      RAISE;
    END IF;
END;
/

-- TRIGGER TRGCLIENTEBI
BEGIN
  EXECUTE IMMEDIATE '
    CREATE OR REPLACE TRIGGER TRGCLIENTEBI
    BEFORE INSERT ON TBCLIENTE
    FOR EACH ROW
    DECLARE
        v_id NUMBER;
    BEGIN
        IF :NEW.IDCLIENTE IS NULL THEN
            SELECT SEQCLIENTE.NEXTVAL INTO v_id FROM DUAL;
            :NEW.IDCLIENTE := v_id;
        END IF;

        IF :NEW.DTCRIACAO IS NULL THEN
            :NEW.DTCRIACAO := SYSTIMESTAMP;
        END IF;
    END;  ';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE IN (-4080, -4090, -931) THEN
      DBMS_OUTPUT.PUT_LINE('Trigger TRGCLIENTEBI já existe.');
    ELSE
      RAISE;
    END IF;
END;
/

CREATE OR REPLACE PACKAGE PKGCLIENTE AS

  TYPE T_CLIENTE_CURSOR IS REF CURSOR;

  FUNCTION FNVALIDAREMAIL(pemail VARCHAR2) RETURN NUMBER;

  FUNCTION FNNORMALIZARCEP(pcep VARCHAR2) RETURN VARCHAR2;

  PROCEDURE PRCINSERIRCLIENTE(
    pnome VARCHAR2, pemail VARCHAR2, pcep VARCHAR2, plogradouro VARCHAR2,
    pbairro VARCHAR2, pcidade VARCHAR2, puf VARCHAR2, pativo NUMBER,
    pid OUT NUMBER
  );

  PROCEDURE PRCATUALIZARCLIENTE(
    pid NUMBER, pnome VARCHAR2, pemail VARCHAR2, pcep VARCHAR2, plogradouro VARCHAR2,
    pbairro VARCHAR2, pcidade VARCHAR2, puf VARCHAR2, pativo NUMBER
  );

  PROCEDURE PRCDELETARCLIENTE(pid NUMBER);

  PROCEDURE PRCLISTARCLIENTES(pnome VARCHAR2, pemail VARCHAR2, vcursor OUT T_CLIENTE_CURSOR);

  FUNCTION FETCH_CLIENTES(vcursor IN OUT T_CLIENTE_CURSOR) RETURN BOOLEAN;

  PROCEDURE PRCGET_CLIENTE(
    vcursor IN OUT T_CLIENTE_CURSOR,
    pidcliente OUT TBCLIENTE.IDCLIENTE%TYPE,
    pnome OUT TBCLIENTE.NOME%TYPE,
    pemail OUT TBCLIENTE.EMAIL%TYPE,
    pcep OUT TBCLIENTE.CEP%TYPE,
    plogradouro OUT TBCLIENTE.LOGRADOURO%TYPE,
    pbairro OUT TBCLIENTE.BAIRRO%TYPE,
    pcidade OUT TBCLIENTE.CIDADE%TYPE,
    puf OUT TBCLIENTE.UF%TYPE,
    pativo OUT TBCLIENTE.ATIVO%TYPE,
    pdtcriacao OUT DATE,
    pdtatualizacao OUT DATE,
    phas_data OUT BOOLEAN
  );

END PKGCLIENTE;
/

CREATE OR REPLACE PACKAGE BODY PKGCLIENTE AS

  TYPE T_CLIENTE_REC IS RECORD (
    IDCLIENTE    TBCLIENTE.IDCLIENTE%TYPE,
    NOME         TBCLIENTE.NOME%TYPE,
    EMAIL        TBCLIENTE.EMAIL%TYPE,
    CEP          TBCLIENTE.CEP%TYPE,
    LOGRADOURO   TBCLIENTE.LOGRADOURO%TYPE,
    BAIRRO       TBCLIENTE.BAIRRO%TYPE,
    CIDADE       TBCLIENTE.CIDADE%TYPE,
    UF           TBCLIENTE.UF%TYPE,
    ATIVO        TBCLIENTE.ATIVO%TYPE,
    DTCRIACAO    TBCLIENTE.DTCRIACAO%TYPE,
    DTATUALIZACAO TBCLIENTE.DTATUALIZACAO%TYPE
  );

  FUNCTION FNVALIDAREMAIL(pemail VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF REGEXP_LIKE(pemail, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') THEN
      RETURN 1;
    END IF;
    RETURN 0;
  END;

  FUNCTION FNNORMALIZARCEP(pcep VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_REPLACE(pcep, '[^0-9]', '');
  END;

  PROCEDURE PRCINSERIRCLIENTE(
    pnome VARCHAR2, pemail VARCHAR2, pcep VARCHAR2, plogradouro VARCHAR2,
    pbairro VARCHAR2, pcidade VARCHAR2, puf VARCHAR2, pativo NUMBER,
    pid OUT NUMBER
  ) IS
  BEGIN
    IF pnome IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'Nome obrigatório.');
    END IF;
    IF FNVALIDAREMAIL(pemail) = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Email inválido.');
    END IF;
    IF LENGTH(FNNORMALIZARCEP(pcep)) != 8 THEN
      RAISE_APPLICATION_ERROR(-20003, 'CEP deve conter 8 dígitos.');
    END IF;
    IF puf NOT IN ('AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS',
      'MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO') THEN
      RAISE_APPLICATION_ERROR(-20004, 'UF inválida.');
    END IF;
    INSERT INTO TBCLIENTE (
      NOME, EMAIL, CEP, LOGRADOURO, BAIRRO, CIDADE, UF, ATIVO, DTATUALIZACAO
    ) VALUES (
      pnome, pemail, FNNORMALIZARCEP(pcep), plogradouro, pbairro, pcidade, puf, NVL(pativo,1), SYSTIMESTAMP
    ) RETURNING IDCLIENTE INTO pid;
  END;

  PROCEDURE PRCATUALIZARCLIENTE(
    pid NUMBER, pnome VARCHAR2, pemail VARCHAR2, pcep VARCHAR2, plogradouro VARCHAR2,
    pbairro VARCHAR2, pcidade VARCHAR2, puf VARCHAR2, pativo NUMBER
  ) IS
    vcount NUMBER;
  BEGIN
    SELECT COUNT(*) INTO vcount FROM TBCLIENTE WHERE IDCLIENTE = pid;
    IF vcount = 0 THEN
      RAISE_APPLICATION_ERROR(-20005, 'Cliente não encontrado.');
    END IF;
    IF pnome IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'Nome obrigatório.');
    END IF;
    IF FNVALIDAREMAIL(pemail) = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Email inválido.');
    END IF;
    IF LENGTH(FNNORMALIZARCEP(pcep)) != 8 THEN
      RAISE_APPLICATION_ERROR(-20003, 'CEP deve conter 8 dígitos.');
    END IF;
    IF puf NOT IN ('AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS',
      'MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO') THEN
      RAISE_APPLICATION_ERROR(-20004, 'UF inválida.');
    END IF;

    UPDATE TBCLIENTE
      SET NOME = pnome,
          EMAIL = pemail,
          CEP = FNNORMALIZARCEP(pcep),
          LOGRADOURO = plogradouro,
          BAIRRO = pbairro,
          CIDADE = pcidade,
          UF = puf,
          ATIVO = NVL(pativo,1),
          DTATUALIZACAO = SYSTIMESTAMP
    WHERE IDCLIENTE = pid;
  END;

  PROCEDURE PRCDELETARCLIENTE(pid NUMBER) IS
  BEGIN
    DELETE FROM TBCLIENTE WHERE IDCLIENTE = pid;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Cliente não existe.');
    END IF;
  END;

  PROCEDURE PRCLISTARCLIENTES(
    pnome VARCHAR2, pemail VARCHAR2, vcursor OUT T_CLIENTE_CURSOR
  ) IS
    vsql VARCHAR2(4000);
  BEGIN
    vsql := 'SELECT IDCLIENTE, NOME, EMAIL, CEP, LOGRADOURO, BAIRRO, CIDADE, UF, ATIVO, CAST(DTCRIACAO AS DATE) DTCRIACAO, CAST(DTATUALIZACAO AS DATE) DTATUALIZACAO FROM TBCLIENTE WHERE 1=1';
    IF pnome IS NOT NULL THEN
      vsql := vsql || ' AND NOME LIKE ''%' || pnome || '%''';
    END IF;
    IF pemail IS NOT NULL THEN
      vsql := vsql || ' AND EMAIL LIKE ''%' || pemail || '%''';
    END IF;
    OPEN vcursor FOR vsql;
  END;

  FUNCTION FETCH_CLIENTES(vcursor IN OUT T_CLIENTE_CURSOR) RETURN BOOLEAN IS
    vid         TBCLIENTE.IDCLIENTE%TYPE;
    vnome       TBCLIENTE.NOME%TYPE;
    vemail      TBCLIENTE.EMAIL%TYPE;
    vcep        TBCLIENTE.CEP%TYPE;
    vlogradouro TBCLIENTE.LOGRADOURO%TYPE;
    vbairro     TBCLIENTE.BAIRRO%TYPE;
    vcidade     TBCLIENTE.CIDADE%TYPE;
    vuf         TBCLIENTE.UF%TYPE;
    vativo      TBCLIENTE.ATIVO%TYPE;
    vdtcriacao  TBCLIENTE.DTCRIACAO%TYPE;
    vdtatualizacao TBCLIENTE.DTATUALIZACAO%TYPE;
  BEGIN
    FETCH vcursor INTO vid, vnome, vemail, vcep, vlogradouro, vbairro, vcidade, vuf, vativo, vdtcriacao, vdtatualizacao;
    IF vcursor%FOUND THEN
      RETURN TRUE;
    ELSE
      RETURN FALSE;
    END IF;
  END;

  PROCEDURE PRCGET_CLIENTE(
    vcursor IN OUT T_CLIENTE_CURSOR,
    pidcliente OUT TBCLIENTE.IDCLIENTE%TYPE,
    pnome OUT TBCLIENTE.NOME%TYPE,
    pemail OUT TBCLIENTE.EMAIL%TYPE,
    pcep OUT TBCLIENTE.CEP%TYPE,
    plogradouro OUT TBCLIENTE.LOGRADOURO%TYPE,
    pbairro OUT TBCLIENTE.BAIRRO%TYPE,
    pcidade OUT TBCLIENTE.CIDADE%TYPE,
    puf OUT TBCLIENTE.UF%TYPE,
    pativo OUT TBCLIENTE.ATIVO%TYPE,
    pdtcriacao OUT DATE,
    pdtatualizacao OUT DATE,
    phas_data OUT BOOLEAN
  ) IS
  BEGIN
    FETCH vcursor INTO
      pidcliente,
      pnome,
      pemail,
      pcep,
      plogradouro,
      pbairro,
      pcidade,
      puf,
      pativo,
      pdtcriacao,
      pdtatualizacao;
    phas_data := vcursor%FOUND;
  END;

END PKGCLIENTE;
/
