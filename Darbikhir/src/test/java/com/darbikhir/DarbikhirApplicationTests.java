package com.darbikhir;

import com.darbikhir.support.TestJwtSupport;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

@SpringBootTest
@ActiveProfiles("test")
@Import(TestJwtSupport.class)
class DarbikhirApplicationTests {

    @Test
    void contextLoads() {
    }
}
